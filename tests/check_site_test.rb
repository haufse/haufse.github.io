require 'minitest/autorun'
require 'tmpdir'
require 'nokogiri'
require_relative '../scripts/check-site'

class CheckSiteLinksTest < Minitest::Test
  def setup
    @temporary = Dir.mktmpdir('site-links-')
    @root = Pathname.new(@temporary)
    @root.join('_config.yml').write("url: https://example.test\n")
    @page = @root.join('index.html')
    @page.write('<html lang="en"><main id="main"><h2 id="études">Education</h2></main></html>')
    @root.join('map.html').write('<html lang="en"></html>')
    @checker = SiteChecks.new(@root, '.')
    @checker.instance_variable_set(:@origin, 'example.test')
    @checker.instance_variable_set(:@baseurl, '')
    @checker.instance_variable_set(:@internal_hosts, ['example.test'])
    @checker.instance_variable_set(:@documents, { @page => Nokogiri::HTML(@page.read) })
  end

  def teardown
    FileUtils.remove_entry(@temporary)
  end

  def errors_for(link)
    @checker.send(:check_link, @page, 'index.html', link)
    @checker.instance_variable_get(:@errors)
  end

  def test_local_fragment_is_not_treated_as_a_filename
    assert_empty errors_for('#main')
  end

  def test_unicode_fragments_work_in_both_forms
    assert_empty errors_for('#études')
    assert_empty errors_for('#%C3%A9tudes')
  end

  def test_query_string_does_not_change_the_local_filename
    assert_empty errors_for('/map.html?lang=de')
  end

  def test_missing_fragment_is_reported
    assert errors_for('#missing').any? { |error| error.include?('missing fragment') }
  end

  def test_missing_file_is_reported
    assert errors_for('/missing/').any? { |error| error.include?('broken internal link') }
  end
end
