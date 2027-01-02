# frozen_string_literal: true
# Publish PDF structure for v0.1.290. No SketchUp.

require 'zlib'
require 'tmpdir'

base = File.expand_path('isoframe_stand_designer/parts', __dir__)
load File.join(base, 'csv_lite.rb')
load File.join(base, 'rates.rb')
load File.join(base, 'publish.rb')
Pub = ISOframe::StandDesigner::Parts::Publish

fails = []
def check(cond, msg)
  if cond
    puts "ok   #{msg}"
  else
    puts "FAIL #{msg}"
    $fails << msg
  end
end
$fails = fails

def chunk(type, data)
  [data.bytesize].pack('N') + type + data + [Zlib.crc32(type + data)].pack('N')
end

def write_png(path, width, height, rgb)
  raw = +''.b
  height.times do |y|
    raw << 0.chr
    width.times do |x|
      i = (y * width + x) * 3
      raw << rgb[i] << rgb[i + 1] << rgb[i + 2]
    end
  end
  ihdr = [width, height, 8, 2, 0, 0, 0].pack('NNCCCCC')
  png = "\x89PNG\r\n\x1A\n".b
  png << chunk('IHDR', ihdr)
  png << chunk('IDAT', Zlib::Deflate.deflate(raw))
  png << chunk('IEND', ''.b)
  File.binwrite(path, png)
  png
end

def pdf_ok(pdf)
  return false unless pdf.start_with?('%PDF-1.4')
  xref = pdf.rindex("\nxref\n")
  return false unless xref
  start = pdf.rindex('startxref')
  return false unless start
  declared = pdf.byteslice(start, 40)[/startxref\n(\d+)/, 1].to_i
  return false unless declared == xref + 1
  pdf.include?('%%EOF')
end

Dir.mktmpdir('isoframe-publish-test') do |dir|
  rgb = [214, 214, 214, 255, 255, 255, 0, 0, 0, 180, 180, 180].pack('C*')
  png = write_png(File.join(dir, 'swatch.png'), 2, 2, rgb)
  img = Pub.png_image(png)
  pictures = [
    ['Plan', img.merge(png: png)],
    ['Front', img.merge(png: png)],
    ['Side', img.merge(png: png)],
    ['Isometric', img.merge(png: png)]
  ]
  box = {
    name: 'Wave', type: 'starter', rgb: [70, 110, 160],
    origin: [0, 0, 0], x: [800, 0, 0], y: [0, 80, 0], z: [0, 0, 2500]
  }
  pdf = Pub.document([box], {
    title: 'Stand', currency: 'GBP', total_price: 10, bags: 1,
    bag_note: 'Wave cases, graphics tubes, and Fabric cases.',
    width_mm: 800, depth_mm: 80, height_mm: 2500,
    floor_width_mm: 5000, floor_depth_mm: 4000,
    total_graphic_price: 257, total_graphic_price_from_area: 181.6,
    unweighted_count: 1, total_weight_kg: 7.5,
    graphic_drops: 1,
    column_totals: { graphic_drops: 1, line_case_fill: 0.4, total_weight_kg: 7.5, line_price: 454, graphic_line_price: 257, graphic_total_weight_kg: 1.5 },
    lines: [{
      part_code: 'WAVE-STARTER-MIDI', part_no: '', qty: 1,
      unit_weight_kg: 7.5, total_weight_kg: 7.5, unit_price: 454, line_price: 454,
      graphic_unit: 'drops', graphic_qty: 1, graphic_weight: 1.5,
      graphic_total_weight_kg: 1.5, graphic_price: 257, graphic_line_price: 257,
      case_fill: 0.4, line_case_fill: 0.4
    }],
    carry_cases: 1
  }, pictures)
  path = File.join(dir, 'stand.pdf')
  File.binwrite(path, pdf)
  check(pdf_ok(pdf), 'PDF header, xref, and startxref agree')
  check(!pdf.include?('ETBT'), 'content streams do not glue ET to BT')
  check(pdf.scan('/MediaBox [0 0 842 595]').size >= 6, 'summary, four views, and parts are each A4 landscape')
  check(pdf.include?('Plan view'), 'the PDF has a plan view page')
  check(pdf.include?('Front view'), 'the PDF has a front view page')
  check(pdf.include?('Side view'), 'the PDF has a side view page')
  check(pdf.include?('Isometric view'), 'the PDF has an isometric view page')
  check(!pdf.include?('Top view') && !pdf.include?('(Top)'), 'the PDF no longer says Top view')
  check(pdf.include?('exclusive of VAT and delivery'), 'the PDF says prices exclude VAT and delivery')
  check(pdf.include?('Weights are indicative only'), 'the PDF says weights are indicative only')
  check(pdf.include?('GFX:') && pdf.include?('drops'), 'the PDF shows GFX drops')
  check(pdf.include?('some parts have no weight yet'), 'the PDF still says no weight yet')
  check(pdf.include?('Graphics price from area'), 'the PDF shows the second graphics price')
  check(!pdf.include?('CASE FILL') && !pdf.include?('(fill '), 'the PDF does not show a case fill total')
  check(Pub::GREY_RGB == [214, 214, 214], 'the picture background is slightly grey')
end

if fails.empty?
  puts "\nALL OK"
else
  puts "\nFAILURES: #{fails.size}"
  exit 1
end
