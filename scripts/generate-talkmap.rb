#!/usr/bin/env ruby
# Build local map data from the same records as the website. No network requests.
require 'date'
require 'json'
require 'optparse'
require 'pathname'
require 'yaml'

options = { check: false }
OptionParser.new do |parser|
  parser.banner = 'Usage: ruby scripts/generate-talkmap.rb [--check]'
  parser.on('--check', 'Fail if map data needs regenerating') { options[:check] = true }
end.parse!

root = Pathname.new(File.expand_path('..', __dir__))
read_yaml = lambda do |text|
  YAML.safe_load(text, permitted_classes: [Date, Time], aliases: false) || {}
end

begin
  locations = read_yaml.call(root.join('_data/talkmap_locations.yml').read)
  events = Hash.new { |hash, key| hash[key] = [] }
  root.join('_talks').glob('*.md').sort.each do |path|
    frontmatter = path.read.match(/\A---\s*\n(.*?)\n---(?:\s*\n|\z)/m)
    next unless frontmatter
    record = read_yaml.call(frontmatter[1])
    next if record['published'] == false || !record['map_city']
    city = record.fetch('map_city')
    raise "#{path.basename}: map_city #{city.inspect} has no coordinates in _data/talkmap_locations.yml" unless locations.key?(city)
    %w[title venue permalink type_key].each do |field|
      raise "#{path.basename}: missing #{field}" if record[field].to_s.strip.empty?
    end
    events[city] << {
      'title' => record['title'], 'venue' => record['venue'],
      'year' => record['year'], 'type' => record['type_key'],
      'url' => record['permalink'], 'order' => record.fetch('sort_order', '')
    }.compact
  end

  points = locations.sort.map do |city, location|
    latitude, longitude = location.values_at('latitude', 'longitude')
    unless latitude.is_a?(Numeric) && longitude.is_a?(Numeric) && (-90..90).cover?(latitude) && (-180..180).cover?(longitude)
      raise "#{city}: invalid latitude or longitude"
    end
    city_events = events[city].sort_by { |event| [event['order'], event['title']] }.reverse
    city_events.each { |event| event.delete('order') }
    Array(location['additional_events']).each do |event|
      city_events << { 'venue' => event.fetch('venue'), 'type' => event.fetch('type_key') }
    end
    raise "#{city}: no talk, visit, or legacy event uses these coordinates" if city_events.empty?
    { 'city' => city, 'latitude' => latitude, 'longitude' => longitude, 'events' => city_events }
  end
  output = "#{JSON.pretty_generate({ 'locations' => points })}\n"
  destination = root.join('talkmap/locations.json')
  if options[:check]
    unless destination.file? && destination.read == output
      warn 'Talk map data is out of date. Run: ruby scripts/generate-talkmap.rb'
      exit 1
    end
    puts "Talk map data is current: #{points.length} locations."
  else
    destination.write(output)
    puts "Generated talkmap/locations.json: #{points.length} locations."
  end
rescue KeyError, RuntimeError, Psych::Exception, Errno::ENOENT => e
  warn "Talk map generation failed: #{e.message}"
  exit 1
end
