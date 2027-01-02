# frozen_string_literal: true
# Publish PNG decode and PDF pictures for v0.1.287. No SketchUp.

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

Dir.mktmpdir('isoframe-publish-test') do |dir|
  rgb = [255, 0, 0, 0, 255, 0, 0, 0, 255, 255, 255, 255].pack('C*')
  png = write_png(File.join(dir, 'swatch.png'), 2, 2, rgb)
  img = Pub.png_image(png)
  check(img[:w] == 2 && img[:h] == 2, 'PNG width and height are read')
  check(img[:raw].bytesize == 12, 'PNG pixels become RGB bytes')
  check(img[:raw].bytes[0, 3] == [255, 0, 0], 'the first PNG pixel stays red')
  check(img[:raw].bytes[9, 3] == [255, 255, 255], 'the last PNG pixel stays white')

  pictures = [
    ['Front', img.merge(png: png)],
    ['Side', img.merge(png: png)],
    ['Isometric', img.merge(png: png)],
    ['Top', img.merge(png: png)]
  ]
  box = {
    name: 'Ripple', type: 'ripple_panel', rgb: [72, 140, 120],
    origin: [0, 0, 0], x: [800, 0, 0], y: [0, 40, 0], z: [0, 0, 2200]
  }
  pdf = Pub.document([box], {
    title: 'Stand', currency: 'GBP', total_price: 10, bags: 1,
    bag_note: 'One carry bag for each module or wall.',
    width_mm: 800, depth_mm: 40, height_mm: 2200,
    floor_width_mm: 5000, floor_depth_mm: 4000
  }, pictures)
  check(pdf.start_with?('%PDF'), 'Publish writes a PDF')
  check(pdf.include?('Front') && pdf.include?('Side') && pdf.include?('Isometric') && pdf.include?('Top'),
        'the PDF names Front, Side, Isometric, and Top')
  check(pdf.include?('/Im1') && pdf.include?('/Im2') && pdf.include?('/Im3') && pdf.include?('/Im4'),
        'the PDF embeds the four pictures')
  check(pdf.include?('/Width 2') && pdf.include?('/Height 2'),
        'the PDF keeps the picture pixel size')
  check(pdf.include?('SketchUp views of the stand'), 'the PDF says the views are SketchUp pictures')
  check(!pdf.include?('not a SketchUp screenshot'), 'the PDF does not call the views drawings')
  check(pdf.include?('800') && pdf.include?('2200'), 'the plan still shows the stand size')
  check(pdf.include?('Floor 5000') && pdf.include?('Floor 4000'), 'the plan dimensions the floor')
  check(!pdf.include?('ETBT'), 'page operators are separated')
  check(pdf.include?('/MediaBox [0 0 842 595]'), 'Publish pages are A4 landscape')
  check(!pdf.include?('/MediaBox [0 0 595 842]'), 'Publish pages are not portrait')

  pdf_path = File.join(dir, 'stand.pdf')
  File.binwrite(pdf_path, pdf)
  saved = Pub.save_pngs!(pdf_path, pictures)
  check(saved.map { |p| File.basename(p) } == %w[stand-front.png stand-side.png stand-isometric.png stand-top.png],
        'Publish saves front, side, isometric, and top PNG files')
  check(saved.all? { |p| File.binread(p).start_with?("\x89PNG".b) },
        'the saved pictures are PNG files')
end

check(Pub::VIEW_W == 3000 && Pub::VIEW_H == 2000, 'print pictures are 3000 by 2000')

if fails.empty?
  puts "\nALL OK"
else
  puts "\nFAILURES: #{fails.size}"
  exit 1
end
