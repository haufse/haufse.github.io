#!/usr/bin/env ruby
# Source checks need only Ruby. HTML checks use Nokogiri from the site's bundle.
require 'date'
require 'optparse'
require 'pathname'
require 'set'
require 'uri'
require 'yaml'

class SiteChecks
  LANGUAGES = %w[en de fr].freeze
  TEMPLATE_TEXT = /This is a sample blog post|This is an item in your portfolio|You can use markdown in this page|The contents above will be part of a list of publications|personal description|Your Name, You\.|Portfolio item number|Blog Post number/i

  def initialize(root, destination = nil)
    @root = Pathname.new(root).expand_path
    @destination = destination && @root.join(destination).expand_path
    @errors = []
    @records = []
    @routes = {}
    @config = yaml('_config.yml') || {}
  end

  def run
    check_sources
    check_html if @destination
    @errors.uniq!
    if @errors.empty?
      puts "Site checks passed: #{@records.length} published source records#{@destination ? " and #{@documents.length} HTML files" : ''}."
      return true
    end
    warn "Site checks failed (#{@errors.length}):"
    @errors.each { |message| warn "  - #{message}" }
    false
  end

  private

  def error(message)
    @errors << message
  end

  def yaml(path)
    YAML.safe_load(@root.join(path).read, permitted_classes: [Date, Time], aliases: true)
  rescue Psych::Exception, Errno::ENOENT => e
    error("#{path}: #{e.message}")
    nil
  end

  def blank?(value)
    value.nil? || (value.respond_to?(:empty?) && value.empty?) || (value.is_a?(String) && value.strip.empty?)
  end

  # /cv, /cv/, and /cv/index.html represent the same public page.
  def route(path)
    path = path.to_s.split(/[?#]/, 2).first.to_s
    path = "/#{path}" unless path.start_with?('/')
    path = path.sub(%r{/index\.html$}, '/')
    path += '/' if File.extname(path).empty? && !path.end_with?('/')
    path
  end

  def add_route(path, source)
    normalized = route(path)
    if @routes[normalized] && @routes[normalized] != source
      error("duplicate route #{normalized}: #{@routes[normalized]} and #{source}")
    end
    @routes[normalized] = source
  end

  def read_records
    directories = ['_pages', '_posts'] + @config.fetch('collections', {}).keys.map { |name| "_#{name}" }
    directories.uniq.each do |directory|
      @root.join(directory).glob('**/*.{md,markdown,html}').sort.each do |path|
        source = path.relative_path_from(@root).to_s
        match = path.read.match(/\A---\s*\n(.*?)\n---(?:\s*\n|\z)/m)
        next unless match
        begin
          data = YAML.safe_load(match[1], permitted_classes: [Date, Time], aliases: true) || {}
        rescue Psych::Exception => e
          error("#{source}: #{e.message}")
          next
        end
        unless data.is_a?(Hash)
          error("#{source}: front matter must be a YAML mapping")
          next
        end
        next if data['published'] == false
        @records << { source: source, data: data }
        translations(data, source)
        if blank?(data['permalink'])
          error("#{source}: add an explicit permalink so its URL is stable")
        else
          add_route(data['permalink'], source)
        end
        Array(data['redirect_from']).each { |path_alias| add_route(path_alias, source) }
        error("#{source}: template placeholder content remains") if path.read.match?(TEMPLATE_TEXT)
      end
    end
  end

  def translations(value, path)
    case value
    when Hash
      if (value.keys & LANGUAGES).any?
        LANGUAGES.each do |language|
          error("#{path}: missing or empty #{language} translation") if blank?(value[language])
        end
      end
      value.each { |key, child| translations(child, "#{path}.#{key}") }
    when Array
      value.each_with_index { |child, index| translations(child, "#{path}[#{index}]") }
    end
  end

  def leaf_paths(value, prefix = '')
    return [prefix] unless value.is_a?(Hash)
    value.flat_map { |key, child| leaf_paths(child, [prefix, key].reject(&:empty?).join('.')) }
  end

  def check_sources
    read_records
    %w[i18n news cv contact publication_categories research-ui].each do |name|
      path = "_data/#{name}.yml"
      next unless @root.join(path).file?
      translations(yaml(path), path)
    end

    check_language_registry
    %w[i18n research-ui].each { |name| check_dictionary("_data/#{name}.yml") }

    check_page_translations
    check_news
    check_cv
    check_publications
    check_research_records
  end

  def check_language_registry
    languages = yaml('_data/languages.yml') || []
    unless languages.is_a?(Array)
      error('_data/languages.yml: expected a list of languages')
      return
    end
    unless languages.all? { |language| language.is_a?(Hash) && language['code'].is_a?(String) }
      error('_data/languages.yml: each language needs a code, name, and locale')
      return
    end
    codes = languages.map { |language| language['code'] }
    error('_data/languages.yml: expected en, de, and fr exactly once') unless codes.sort == LANGUAGES.sort
    languages.each do |language|
      %w[name locale].each do |key|
        error("_data/languages.yml: #{language['code']} has no #{key}") if blank?(language[key])
      end
    end
  end

  def check_dictionary(path)
    dictionary = yaml(path) || {}
    expected_keys = leaf_paths(dictionary['en'] || {})
    LANGUAGES.each do |language|
      language_keys = leaf_paths(dictionary[language] || {})
      (expected_keys - language_keys).each { |key| error("#{path}: #{language}.#{key} is missing") }
      (language_keys - expected_keys).each { |key| error("#{path}: #{language}.#{key} has no English equivalent") }
      check_empty_labels(dictionary[language], "#{path}.#{language}")
    end
  end

  def check_empty_labels(value, path)
    if value.is_a?(Hash)
      error("#{path}: empty translation dictionary") if value.empty?
      value.each { |key, child| check_empty_labels(child, "#{path}.#{key}") }
    elsif value.is_a?(Array)
      value.each_with_index { |child, index| check_empty_labels(child, "#{path}[#{index}]") }
    elsif blank?(value)
      error("#{path}: empty label")
    end
  end

  def check_page_translations
    pages = @records.select { |record| record[:source].start_with?('_pages/') }
    pages.each do |record|
      data = record[:data]
      error("#{record[:source]}: missing translation_key") if blank?(data['translation_key'])
      unless LANGUAGES.include?(data['lang'])
        error("#{record[:source]}: lang must be en, de, or fr")
        next
      end
      next if blank?(data['permalink'])
      expected_prefix = data['lang'] == 'en' ? '/' : "/#{data['lang']}/"
      error("#{record[:source]}: permalink must start with #{expected_prefix}") unless route(data['permalink']).start_with?(expected_prefix)
      if data['lang'] == 'en' && route(data['permalink']).match?(%r{\A/(de|fr)/})
        error("#{record[:source]}: English permalink uses a translated language prefix")
      end
    end
    groups = pages.group_by { |record| record[:data]['translation_key'] }
    groups.each do |key, records|
      next if blank?(key)
      LANGUAGES.each do |language|
        count = records.count { |record| record[:data]['lang'] == language }
        error("translation_key #{key}: expected one #{language} page, found #{count}") unless count == 1
      end
    end
    navigation = yaml('_data/navigation.yml') || {}
    i18n = yaml('_data/i18n.yml') || {}
    Array(navigation['main']).each do |item|
      key = item['key']
      if blank?(key) || !groups.key?(key)
        error("_data/navigation.yml: #{key.inspect} has no equivalent pages")
      end
      LANGUAGES.each do |language|
        label = i18n.fetch(language, {}).fetch('nav', {})[key]
        error("_data/navigation.yml: #{key.inspect} has no #{language} navigation label") if blank?(label)
      end
    end
  end

  def check_news
    news = yaml('_data/news.yml') || []
    ids = Set.new
    news.each_with_index do |entry, index|
      path = "_data/news.yml[#{index}]"
      error("#{path}: id is required and must be unique") if blank?(entry['id']) || !ids.add?(entry['id'])
      error("#{path}: period must be YYYY or YYYY-MM") unless entry['period'].to_s.match?(/\A\d{4}(?:-(?:0[1-9]|1[0-2]))?\z/)
      LANGUAGES.each do |language|
        error("#{path}.text: missing #{language} translation") if blank?(entry.fetch('text', {})[language])
      end
    end
  end

  def check_cv
    cv = yaml('_data/cv.yml') || {}
    sections = Set.new
    Array(cv['sections']).each do |section|
      path = "_data/cv.yml section #{section['id'].inspect}"
      error("#{path}: id is required and must be unique") if blank?(section['id']) || !sections.add?(section['id'])
      LANGUAGES.each { |language| error("#{path}: missing #{language} title") if blank?(section.fetch('title', {})[language]) }
      if section['collection']
        error("#{path}: unknown collection") unless %w[publications talks teaching].include?(section['collection'])
      end
      Array(section['entries']).each_with_index do |entry, index|
        entry_path = "#{path} entry #{index}"
        if entry['visit']
          visits = @records.select { |record| record[:source].start_with?('_talks/') && record[:data]['record_id'] == entry['visit'] }
          error("#{entry_path}: visit must reference exactly one research visit") unless visits.length == 1 && visits[0][:data]['type_key'] == 'visit'
          next
        end
        error("#{entry_path}: period is required") if blank?(entry['period']) && section['id'] != 'skills'
        LANGUAGES.each { |language| error("#{entry_path}: missing #{language} title") if blank?(entry.fetch('title', {})[language]) }
        if entry['institution'] && !cv.fetch('institutions', {}).key?(entry['institution'])
          error("#{entry_path}: unknown institution #{entry['institution']}")
        end
        Array(entry['details']).each do |detail|
          next unless detail.is_a?(Hash)
          detail.each_value do |text|
            text.to_s.scan(/%([a-zA-Z_][a-zA-Z0-9_]*)%/).flatten.each do |fact|
              error("#{entry_path}: missing fact #{fact} used in a translation") if blank?(entry.fetch('facts', {})[fact])
            end
          end
        end
      end
    end
  end

  def check_publications
    categories = yaml('_data/publication_categories.yml') || []
    ids = categories.map { |category| category['id'] }
    error('_data/publication_categories.yml: duplicate category ids') unless ids.uniq == ids
    @records.select { |record| record[:source].start_with?('_publications/') }.each do |record|
      category = record[:data]['category']
      error("#{record[:source]}: unknown publication category #{category.inspect}") unless ids.include?(category)
      %w[authors year status].each do |key|
        error("#{record[:source]}: #{key} is required") if blank?(record[:data][key])
      end
      statuses = %w[published_online accepted submitted working thesis]
      error("#{record[:source]}: unknown publication status") unless statuses.include?(record[:data]['status'])
    end
  end

  def check_research_records
    @records.each do |record|
      source = record[:source]
      data = record[:data]
      next unless source.match?(%r{\A_(publications|talks|teaching)/})
      translations(data, source)
      if data['cv_entry']
        entry = data['cv_entry']
        error("#{source}: CV visit needs a record_id") if blank?(data['record_id'])
        error("#{source}: unknown CV institution") unless (yaml('_data/cv.yml') || {}).fetch('institutions', {}).key?(entry['institution'])
        LANGUAGES.each { |language| error("#{source}: missing CV visit title #{language}") if blank?(entry.fetch('title', {})[language]) }
      end
      %w[title sort_order].each { |key| error("#{source}: #{key} is required") if blank?(data[key]) }
      if source.start_with?('_talks/')
        types = %w[talk contributed invited poster workshop visit contribution]
        error("#{source}: unknown talk type_key") unless types.include?(data['type_key'])
        error("#{source}: date_precision must be day or year") unless %w[day year].include?(data['date_precision'])
        error("#{source}: year is required") if blank?(data['year'])
        if data['date_precision'] == 'day'
          begin
            raise Date::Error unless data['date'].to_s.match?(/\A\d{4}-\d{2}-\d{2}\z/)
            Date.iso8601(data['date'].to_s)
          rescue Date::Error
            error("#{source}: day precision needs a valid date in YYYY-MM-DD format")
          end
        end
      elsif source.start_with?('_teaching/')
        error("#{source}: period is required") if blank?(data['period'])
        %w[titles descriptions].each do |field|
          LANGUAGES.each { |language| error("#{source}: missing #{field}.#{language}") if blank?(data.fetch(field, {})[language]) }
        end
      end
    end
  end

  def document_url(path)
    relative = path.relative_path_from(@destination).to_s
    relative == 'index.html' ? '/' : "/#{relative}".sub(%r{/index\.html$}, '/')
  end

  def check_html
    require 'nokogiri'
    unless @destination.directory?
      error("#{@destination}: build the site first with bundle exec jekyll build")
      @documents = {}
      return
    end
    @documents = @destination.glob('**/*.html').to_h { |path| [path, Nokogiri::HTML(path.read)] }
    error("#{@destination}: no HTML files found") if @documents.empty?
    @origin = URI.parse(@config.fetch('url')).host
    @baseurl = @config.fetch('baseurl', '').to_s.sub(%r{/$}, '')
    @internal_hosts = [@origin, "#{@config.fetch('repository', '').split('/').first}.github.io"]
    @documents.each do |path, document|
      source = path.relative_path_from(@destination).to_s
      html = document.at_css('html')
      unless html
        error("#{source}: missing HTML document")
        next
      end
      redirect = document.at_css('meta[http-equiv="refresh"]')
      if !redirect && html['lang'].to_s.empty?
        error("#{source}: html lang is missing")
      end
      if document.text.match?(TEMPLATE_TEXT)
        error("#{source}: template placeholder content was published")
      end
      if document.text.match?(/%[a-zA-Z_][a-zA-Z0-9_]*%/)
        error("#{source}: an untranslated fact placeholder was published")
      end
      duplicates = document.css('[id]').map { |element| element['id'] }.group_by(&:itself).select { |_id, values| values.length > 1 }.keys
      duplicates.each { |id| error("#{source}: duplicate HTML id #{id.inspect}") }
      document.css('a[href], link[href], [src], [poster], [srcset]').each do |element|
        %w[href src poster].each do |attribute|
          next unless element[attribute]
          check_link(path, source, element[attribute])
        end
        next unless element['srcset'] && !element['srcset'].start_with?('data:')
        element['srcset'].split(',').each { |candidate| check_link(path, source, candidate.strip.split(/\s+/).first) }
      end
      expected_language = source.match(%r{\A(de|fr)/})&.captures&.first || 'en'
      next if redirect # Jekyll redirect documents have no shared layout.
      actual_language = html['lang'].to_s.split('-').first
      error("#{source}: expected html lang #{expected_language}, found #{actual_language}") unless actual_language == expected_language
    end
    @records.each do |record|
      check_link(@destination.join('index.html'), record[:source], "#{@baseurl}#{record[:data]['permalink']}")
      Array(record[:data]['redirect_from']).each do |path_alias|
        check_link(@destination.join('index.html'), record[:source], "#{@baseurl}#{path_alias}")
      end
    end
    check_page_metadata
  rescue LoadError
    @documents = {}
    error('HTML checks need the site bundle; run bundle install, then bundle exec ruby scripts/check-site.rb --site _site')
  end

  def check_page_metadata
    pages = @records.select { |record| record[:source].start_with?('_pages/') }
    groups = pages.group_by { |record| record[:data]['translation_key'] }
    pages.each do |record|
      data = record[:data]
      path = @destination.join(data['permalink'].to_s.delete_prefix('/'))
      path = path.join('index.html') if path.directory?
      document = @documents[path]
      next unless document
      expected_url = "#{@config['url'].to_s.sub(%r{/$}, '')}#{@baseurl}#{data['permalink']}"
      canonical = document.at_css('link[rel="canonical"]')
      error("#{record[:source]}: canonical URL must be #{expected_url}") unless canonical && canonical['href'] == expected_url
      error("#{record[:source]}: page title is empty") if blank?(document.at_css('title')&.text)
      error("#{record[:source]}: meta description is empty") if blank?(document.at_css('meta[name="description"]')&.[]('content'))
      next if blank?(data['translation_key'])
      Array(groups[data['translation_key']]).each do |equivalent|
        language = equivalent[:data]['lang']
        href = "#{@config['url'].to_s.sub(%r{/$}, '')}#{@baseurl}#{equivalent[:data]['permalink']}"
        found = document.css('link[rel="alternate"][hreflang]').any? do |link|
          link['hreflang'] == language && link['href'] == href
        end
        error("#{record[:source]}: missing #{language} alternate URL #{href}") unless found
      end
    end
  end

  def check_link(page, source, raw)
    return if raw.nil? || raw.empty?
    # Encode spaces and Unicode without escaping URI delimiters such as '#'.
    # Escaping the entire string turns a valid fragment into a nonexistent file.
    encoded = raw.strip.gsub(/[^\x21-\x7e]/) { |character| character.bytes.map { |byte| '%%%02X' % byte }.join }
    link = URI.parse(encoded)
    return if link.scheme && !%w[http https].include?(link.scheme)
    return if link.host && !@internal_hosts.include?(link.host)
    base = "https://#{@origin}#{@baseurl}#{document_url(page)}"
    resolved = URI.join(base, link.to_s)
    path = URI::DEFAULT_PARSER.unescape(resolved.path)
    unless @baseurl.empty?
      unless path == @baseurl || path.start_with?("#{@baseurl}/")
        error("#{source}: internal URL #{raw.inspect} does not include baseurl #{@baseurl}")
        return
      end
      path = path.delete_prefix(@baseurl)
    end
    target = @destination.join(path.delete_prefix('/')).cleanpath
    unless target.to_s.start_with?("#{@destination}/") || target == @destination
      error("#{source}: internal URL escapes the site: #{raw.inspect}")
      return
    end
    target = target.join('index.html') if target.directory?
    target = Pathname.new("#{target}.html") if !target.file? && Pathname.new("#{target}.html").file?
    unless target.file?
      error("#{source}: broken internal link #{raw.inspect}")
      return
    end
    return if blank?(resolved.fragment) || !@documents.key?(target)
    fragment = URI::DEFAULT_PARSER.unescape(resolved.fragment)
    return if fragment.start_with?(':~:text=')
    document = @documents[target]
    found = document.css('[id], a[name]').any? { |element| element['id'] == fragment || element['name'] == fragment }
    error("#{source}: missing fragment in #{raw.inspect}") unless found
  rescue URI::InvalidURIError => e
    error("#{source}: invalid link #{raw.inspect}: #{e.message}")
  end
end

if $PROGRAM_NAME == __FILE__
  options = { root: File.expand_path('..', __dir__) }
  OptionParser.new do |parser|
    parser.banner = 'Usage: ruby scripts/check-site.rb [--site _site] [--root PATH]'
    parser.on('--site PATH', 'Also check every generated HTML link and asset') { |path| options[:site] = path }
    parser.on('--root PATH', 'Site source directory (defaults to the repository)') { |path| options[:root] = path }
  end.parse!
  exit(SiteChecks.new(options[:root], options[:site]).run ? 0 : 1)
end
