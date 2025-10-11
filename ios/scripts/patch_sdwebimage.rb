#!/usr/bin/env ruby
# Patch SDWebImage typeof -> __typeof__ for Xcode 16 compatibility
# Usage: cd ios && ruby scripts/patch_sdwebimage.rb
require 'fileutils'
require 'pathname'

ROOT = Pathname.new(File.expand_path(File.join(__dir__, '..'))).realpath
PODS_DIR = ROOT.join('Pods')
TARGET_POD = 'SDWebImage'
BACKUP_DIR = ROOT.join('patch_backups', "sdwebimage_#{Time.now.strftime('%Y%m%d_%H%M%S')}")

unless PODS_DIR.exist?
  warn "ERROR: Pods directory not found at #{PODS_DIR}. Run this from the ios/ folder after pod install."
  exit 2
end

pod_root_glob = PODS_DIR.join('**', TARGET_POD, '**', '*.{m,h,mm,c,cpp}')
files = Dir.glob(pod_root_glob.to_s, File::FNM_CASEFOLD)

if files.empty?
  puts "No files found for pod '#{TARGET_POD}' under #{PODS_DIR}. Nothing to do."
  exit 0
end

puts "Found #{files.size} candidate files under #{TARGET_POD}. Scanning for 'typeof('..."

patched = []
errors = []

files.each do |fpath|
  begin
    text = File.read(fpath, mode: 'rb') # read raw bytes to avoid encoding issues
    # Only replace plain 'typeof(' occurrences not already '__typeof__('
    if text =~ /\btypeof\(/ && text !~ /__typeof__\(/
      # create backup
      backup_path = BACKUP_DIR.join(fpath.sub("#{ROOT}/", ''))
      FileUtils.mkdir_p(backup_path.dirname)
      FileUtils.cp(fpath, backup_path)

      # Make file writable if it's read-only
      original_mode = File.stat(fpath).mode
      FileUtils.chmod(0644, fpath) unless File.writable?(fpath)

      new_text = text.gsub(/\btypeof\(/, '__typeof__(')
      File.open(fpath, 'wb') { |fh| fh.write(new_text) }
      
      # Restore original permissions
      FileUtils.chmod(original_mode, fpath)
      
      patched << fpath
      puts "Patched: #{fpath}"
    end
  rescue => e
    errors << { file: fpath, error: e.message }
    warn "Failed to patch #{fpath}: #{e.message}"
  end
end

puts "\nSummary:"
puts "  Files scanned: #{files.size}"
puts "  Files patched: #{patched.size}"
puts "  Backup directory: #{BACKUP_DIR}" if patched.any?
if errors.any?
  puts "  Errors: #{errors.size}"
  errors.each { |er| puts "    - #{er[:file]} : #{er[:error]}" }
  exit 3
end

if patched.empty?
  puts "No transformations required (no 'typeof(' occurrences changed)."
  exit 0
else
  puts "Patched files committed to disk. Please commit changes or keep in sync with your team."
  exit 0
end

