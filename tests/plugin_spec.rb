# frozen_string_literal: true

require 'json'

# Run with `./bin/trmnlp test --report report`.
# Docs: https://github.com/usetrmnl/trmnlp/blob/main/docs/testing.md
RSpec.describe 'GO Transit Dashboard' do
  let(:sample_data) do
    JSON.parse(File.read(File.expand_path('../assets/demo/sample-data.json', __dir__)))
  end

  # The polling URL is interpolated with the custom fields below, so match any
  # dashboard request and answer it with realistic GO Transit data.
  let(:mocks) do
    {
      /gta-go-transit\.gohk\.xyz\/api\/V1\/dashboard/ => { json: sample_data }
    }
  end

  let(:custom_fields) do
    {
      'line' => 'LE',
      'station_id' => 'OS',
      'time_format' => '12h',
      'show_alerts' => 'true',
      'departures_count' => '3'
    }
  end

  # Every view on TRMNL's devices (OG 1-bit/2-bit, TRMNL X, Frame), landscape &
  # portrait, dark mode, API failures, select/boolean options, cut text, blank
  # screens, leaked values, and transform limits.
  it_behaves_like 'a publishable recipe'

  context 'with sample data' do
    %w[full half_horizontal half_vertical quadrant].each do |view|
      it "renders the #{view} view without overflow or problems" do
        screen = trmnl.render(view:, mocks:, custom_fields:)
        expect(screen).to have_text('Oshawa GO')
        expect(screen).to have_text('9:34')
        expect(screen).to have_no_overflow
        expect(screen).to have_no_problems
      end
    end

    it 'renders the schedule when the worker omits has_data' do
      legacy_worker_data = sample_data.reject { |key, _| key == 'has_data' }
      screen = trmnl.render(view: 'full', variables: legacy_worker_data, custom_fields:)
      expect(screen).to have_text('Oshawa GO')
      expect(screen).not_to have_text('SETUP REQUIRED')
      expect(screen).to have_no_overflow
    end

    it 'renders cleanly at large text scale without overflow' do
      screen = trmnl.render(view: 'full', text_scale: 'large', mocks:, custom_fields:)
      expect(screen).to have_text('9:34')
      expect(screen).to have_no_overflow
      expect(screen).to have_no_problems
    end

    it 'hides alerts when show_alerts is disabled' do
      screen = trmnl.render(
        view: 'full',
        variables: sample_data.merge('has_alerts' => false, 'alerts' => 'No active alerts'),
        custom_fields: custom_fields.merge('show_alerts' => 'false')
      )
      expect(screen).not_to have_text('Service alerts')
      expect(screen).to have_text('9:34')
      expect(screen).to have_no_overflow
    end

    it 'shows two departures when departures_count is 2' do
      two_departures = sample_data.merge(
        'has_alerts' => false,
        'departures_count' => 2,
        'direction_1' => sample_data['direction_1'].reject { |key, _| key == 'later' },
        'direction_2' => sample_data['direction_2'].reject { |key, _| key == 'later' }
      )
      screen = trmnl.render(
        view: 'full',
        variables: two_departures,
        custom_fields: custom_fields.merge('departures_count' => '2')
      )
      expect(screen).to have_text('9:34')
      expect(screen).not_to have_text('10:14')
      expect(screen).to have_no_overflow
    end

    it 'renders 24-hour times' do
      times_24h = sample_data.merge(
        'time_format' => '24h',
        'direction_1' => sample_data['direction_1'].merge('arriving' => '21:34', 'next' => '21:44', 'later' => '22:14'),
        'direction_2' => sample_data['direction_2'].merge('arriving' => '21:42', 'next' => '22:12', 'later' => '22:42')
      )
      screen = trmnl.render(view: 'full', variables: times_24h, custom_fields: custom_fields.merge('time_format' => '24h'))
      expect(screen).to have_text('21:34')
      expect(screen).not_to have_text('9:34')
      expect(screen).to have_no_overflow
    end
  end

  context 'with branded line colors on color devices' do
    line_colors = {
      'LE' => 'bg--red',
      'LW' => 'bg--red',
      'MI' => 'bg--orange',
      'KI' => 'bg--green',
      'BR' => 'bg--blue',
      'RH' => 'bg--purple',
      'ST' => 'bg--yellow'
    }

    line_colors.each do |code, css_class|
      %w[og_bwry frame].each do |device|
        it "uses #{css_class} for #{code} on #{device}" do
          variables = sample_data.merge('line_code' => code, 'line_name' => "#{code} line")
          render_opts = {
            view: 'full',
            device:,
            variables:,
            custom_fields: custom_fields.merge('line' => code)
          }
          render_opts[:palette] = device == 'frame' ? 'color-6a' : 'color-4bwry'
          screen = trmnl.render(**render_opts)
          expect(screen).to have_css(".label.#{css_class}", text: code)
          expect(screen).to have_no_overflow
          expect(screen).to have_no_problems
        end
      end
    end

    it 'shows the line badge in compact layouts' do
      %w[half_horizontal quadrant].each do |view|
        screen = trmnl.render(
          view:,
          device: 'og_bwry',
          palette: 'color-4bwry',
          variables: sample_data.merge('line_code' => 'KI', 'line_name' => 'Kitchener'),
          custom_fields: custom_fields.merge('line' => 'KI')
        )
        expect(screen).to have_css('.label.bg--green', text: 'KI')
        expect(screen).to have_no_overflow
      end
    end
  end

  context 'with worst-case long strings across devices and orientations' do
    let(:long_alert) do
      'Lakeshore East service adjustment: trains are operating with significant delays between ' \
        'Oshawa and Whitby due to scheduled track maintenance and signal upgrades. ' \
        'Please allow extra travel time and listen for announcements.'
    end
    let(:long_title) { 'Supercalifragilistic Oshawa GO Station' }
    let(:normalized_title) { long_title.gsub(/\s+/, ' ') }
    let(:worst_case_variables) do
      sample_data.merge(
        'station' => long_title,
        'line_name' => 'Lakeshore East Replacement Bus Service',
        'alerts' => long_alert,
        'direction_1' => sample_data['direction_1'].merge('label' => 'To Union Station via Express'),
        'direction_2' => sample_data['direction_2'].merge('label' => 'To Oshawa GO via Whitby')
      )
    end

    %w[amazon_kindle_2024 og_png og_bwry v2 frame].each do |device|
      %w[landscape portrait].each do |orientation|
        %w[full half_horizontal half_vertical quadrant].each do |view|
          it "renders full text without truncation on #{device} (#{orientation}, #{view})" do
            render_opts = {
              view:,
              device:,
              orientation:,
              variables: worst_case_variables,
              custom_fields:
            }
            render_opts[:palette] = 'color-6a' if device == 'frame'
            screen = trmnl.render(**render_opts)
            expect(screen.text.gsub(/\s+/, ' ')).to include(normalized_title)
            expect(screen).to have_no_cut_text
            expect(screen).to have_no_overflow
            expect(screen).to have_no_problems
          end
        end
      end
    end
  end

  # Data-variation matrix parsed by scripts/generate-layout-tests-md.js to build
  # tests/LAYOUT_TESTS.md. Keep the example description in the expected format:
  # "[id] Label renders on device (orientation, view)".
  context 'data variation scenarios' do
    scenarios = [
      {
        id: 'empty',
        label: 'Empty / no-data state',
        payload: { 'has_data' => false, 'station' => nil, 'line_name' => nil, 'alerts' => nil, 'has_alerts' => false, 'updated_at' => nil },
        fields: {},
        expected_text: 'SETUP'
      },
      {
        id: 'minimal',
        label: 'Minimal / ultra-short values',
        payload: {
          'has_data' => true,
          'station' => 'GO',
          'line_name' => 'GO',
          'line_code' => 'LE',
          'direction_1' => {
            'origin' => 'GO', 'destination' => 'UN', 'label' => 'To UN',
            'arriving' => '1:00 AM', 'arriving_status' => 'On Time',
            'next' => '1:15 AM', 'next_status' => 'On Time'
          },
          'direction_2' => {
            'origin' => 'UN', 'destination' => 'GO', 'label' => 'To GO',
            'arriving' => '1:05 AM', 'arriving_status' => 'On Time',
            'next' => '1:20 AM', 'next_status' => 'On Time'
          },
          'alerts' => '', 'has_alerts' => false, 'updated_at' => ''
        },
        fields: { 'departures_count' => '2' },
        expected_text: '1:00'
      },
      {
        id: 'long_text',
        label: 'Very long text & unbreakable words',
        payload: {
          'has_data' => true,
          'station' => 'Supercalifragilistic GO Station',
          'line_name' => 'Lakeshore East Replacement Bus Service',
          'line_code' => 'LE',
          'direction_1' => {
            'origin' => 'Supercalifragilistic GO Station', 'destination' => 'Union Station', 'label' => 'To Union Station via Express',
            'arriving' => '23:59', 'arriving_status' => 'On Time',
            'next' => '23:49', 'next_status' => 'Delayed',
            'later' => '23:39', 'later_status' => 'On Time'
          },
          'direction_2' => {
            'origin' => 'Union Station', 'destination' => 'Supercalifragilistic GO Station', 'label' => 'To Supercalifragilistic GO Station',
            'arriving' => '23:58', 'arriving_status' => 'On Time',
            'next' => '23:48', 'next_status' => 'On Time',
            'later' => '23:38', 'later_status' => 'Delayed'
          },
          'alerts' => 'Lakeshore East service adjustment: trains are operating with significant delays between Oshawa and Whitby due to scheduled track maintenance and signal upgrades. Please allow extra travel time and listen for announcements.',
          'has_alerts' => true,
          'updated_at' => '2/16/2026, 11:30:00 PM',
          'time_format' => '24h'
        },
        fields: { 'time_format' => '24h' },
        expected_text: '23:59'
      },
      {
        id: 'dense',
        label: 'Dense / high-volume data',
        payload: {
          'has_data' => true,
          'station' => 'Union Station',
          'line_name' => 'Lakeshore West',
          'line_code' => 'LW',
          'direction_1' => {
            'origin' => 'Union Station', 'destination' => 'Hamilton GO Centre', 'label' => 'To Hamilton GO Centre',
            'arriving' => '12:45', 'arriving_status' => 'Delayed',
            'next' => '12:55', 'next_status' => 'Delayed',
            'later' => '13:05', 'later_status' => 'On Time'
          },
          'direction_2' => {
            'origin' => 'Hamilton GO Centre', 'destination' => 'Union Station', 'label' => 'To Union Station',
            'arriving' => '12:47', 'arriving_status' => 'On Time',
            'next' => '12:57', 'next_status' => 'Delayed',
            'later' => '13:07', 'later_status' => 'On Time'
          },
          'alerts' => 'Multiple service updates: track work between Oakville and Burlington, signal maintenance near Clarkson, and a scheduled platform change at Union Station. Expect delays of 15-20 minutes.',
          'has_alerts' => true,
          'updated_at' => '2/16/2026, 12:40:00 PM',
          'time_format' => '24h'
        },
        fields: { 'time_format' => '24h', 'departures_count' => '3' },
        expected_text: '12:45'
      },
      {
        id: 'toggled',
        label: 'Alternate formats & custom field toggles',
        payload: {
          'has_data' => true,
          'station' => 'Oshawa GO',
          'line_name' => 'Lakeshore East',
          'line_code' => 'LE',
          'direction_1' => {
            'origin' => 'Oshawa GO', 'destination' => 'Union Station', 'label' => 'To Union Station',
            'arriving' => '9:34 PM', 'arriving_status' => 'On Time',
            'next' => '9:44 PM', 'next_status' => 'Delayed'
          },
          'direction_2' => {
            'origin' => 'Union Station', 'destination' => 'Oshawa GO', 'label' => 'To Oshawa GO',
            'arriving' => '9:42 PM', 'arriving_status' => 'On Time',
            'next' => '10:12 PM', 'next_status' => 'On Time'
          },
          'alerts' => '', 'has_alerts' => false, 'updated_at' => '',
          'time_format' => '12h'
        },
        fields: { 'show_alerts' => 'false', 'departures_count' => '2' },
        expected_text: '9:44'
      }
    ]

    targets = %w[og_png og_bwry v2 frame]

    scenarios.each do |scenario|
      context "[#{scenario[:id]}] #{scenario[:label]}" do
        targets.each do |device|
          %w[landscape portrait].each do |orientation|
            %w[full half_horizontal half_vertical quadrant].each do |view|
              it "renders on #{device} (#{orientation}, #{view})" do
                render_opts = {
                  view:,
                  device:,
                  orientation:,
                  variables: sample_data.merge(scenario[:payload]),
                  custom_fields: custom_fields.merge(scenario[:fields])
                }
                render_opts[:palette] = 'color-6a' if device == 'frame'
                render_opts[:palette] = 'color-4bwry' if device == 'og_bwry'
                screen = trmnl.render(**render_opts)
                expect(screen.text.gsub(/\s+/, ' ')).to include(scenario[:expected_text])
                expect(screen).to have_no_cut_text
                expect(screen).to have_no_overflow
                expect(screen).to have_no_problems
              end
            end
          end
        end
      end
    end
  end
end
