#!/usr/bin/env ruby
# frozen_string_literal: true

require "pathname"
require "uri"

root = Pathname(__dir__).join("..").expand_path
pages = {
  "index.html" => "en",
  "privacy/index.html" => "en",
  "support/index.html" => "en",
  "uk/index.html" => "uk",
  "uk/privacy/index.html" => "uk",
  "uk/support/index.html" => "uk"
}
errors = []

pages.each do |relative_path, language|
  path = root.join(relative_path)
  unless path.file?
    errors << "Missing stable page: #{relative_path}"
    next
  end

  html = path.read
  errors << "#{relative_path}: missing HTML5 doctype" unless html.match?(/\A<!doctype html>/i)
  errors << "#{relative_path}: expected lang=\"#{language}\"" unless html.include?(%(<html lang="#{language}">))
  errors << "#{relative_path}: missing UTF-8 charset" unless html.match?(/<meta\s+charset="UTF-8">/i)
  errors << "#{relative_path}: missing responsive viewport" unless html.match?(/<meta name="viewport" content="width=device-width, initial-scale=1(?:\.0)?">/)
  errors << "#{relative_path}: missing title" unless html.match?(/<title>[^<]+<\/title>/)

  html.scan(/href="([^"]+)"/).flatten.each do |href|
    uri = URI.parse(href)
    next if uri.scheme || href.start_with?("#", "mailto:")

    target = href.start_with?("/") ? root.join(href.delete_prefix("/")) : path.dirname.join(href)
    target = target.cleanpath
    target = target.join("index.html") if target.directory? || href.end_with?("/")
    errors << "#{relative_path}: broken internal link #{href}" unless target.file?
  rescue URI::InvalidURIError
    errors << "#{relative_path}: invalid link #{href}"
  end
end

required_labels = {
  "support/index.html" => ["Export Inventory", "Back Up Inventory", "Restore from Backup"],
  "uk/support/index.html" => ["Експортувати інвентар", "Створити резервну копію", "Відновити з резервної копії"]
}
required_labels.each do |relative_path, labels|
  html = root.join(relative_path).read
  labels.each do |label|
    errors << "#{relative_path}: missing required UI label #{label.inspect}" unless html.include?(label)
  end
end

reciprocal_links = {
  "privacy/index.html" => "../uk/privacy/",
  "uk/privacy/index.html" => "../../privacy/",
  "support/index.html" => "../uk/support/",
  "uk/support/index.html" => "../../support/"
}
reciprocal_links.each do |relative_path, href|
  html = root.join(relative_path).read
  errors << "#{relative_path}: missing reciprocal language link #{href}" unless html.include?(%(href="#{href}"))
end

all_html = pages.keys.map { |relative_path| root.join(relative_path).read }.join("\n")
errors << "Pages still reference the retired repository owner" if all_html.include?("github.com/Stradivarius23/")

if errors.empty?
  puts "Validated #{pages.length} English and Ukrainian pages, stable paths, and internal links."
else
  warn errors.join("\n")
  exit 1
end
