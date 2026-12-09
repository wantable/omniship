module Omniship
  module USPS
    module Track
      class Request
        TEST_URL = 'https://api-cat.usps.com/'.freeze
        LIVE_URL = 'https://apis.usps.com/'.freeze

        TRACK_PATH = 'tracking/v3r2/tracking'.freeze

        class << self
          def endpoint
            return TEST_URL if USPS.test == true

            LIVE_URL
          end

          def track(tracking_number, bearer_token, options)
            options ||= {}

            raise 'bearer_token is required' if bearer_token.nil?

            response = track_shipment(tracking_number, bearer_token, options)

            if response.key?('errors') || response.key?('error') || response['success'] == false
              raise Error.new(response)
            end

            Response.new(response)
          end

          private

          # https://apis.usps.com/tracking/v3r2
          def track_shipment(tracking_number, bearer_token, options)
            url = endpoint + TRACK_PATH

            body = [{ 'trackingNumber' => tracking_number }]
            body[0]['mailingDate'] = options[:mailing_date] if options.key?(:mailing_date)
            body[0]['destinationZIPCode'] = options[:destination_zip_code] if options.key?(:destination_zip_code)
            body[0]['includeVeriPoint'] = options[:include_veri_point] if options.key?(:include_veri_point)

            headers = {
              'Authorization' => "Bearer #{bearer_token}",
              'Content-Type' => 'application/json',
              accept: :json
            }

            headers['X-Forwarded-For'] = USPS.client_ip unless USPS.client_ip.nil?

            if Omniship.debug
              puts url
              puts 'Headers:'
              puts headers.to_json
              puts 'Body:'
              puts body.to_json
            end

            raw_response = RestClient::Request.execute(
              method: :post,
              url: url,
              payload: body.to_json,
              content_type: 'application/json',
              accept: 'application/json',
              timeout: Omniship.track_timeout,
              open_timeout: Omniship.track_timeout,
              headers: headers
            )

            puts raw_response&.body if Omniship.debug

            parsed = JSON.parse(raw_response.body)
            parsed.is_a?(Array) ? parsed[0] : parsed
          rescue RestClient::NotFound, RestClient::BadRequest, RestClient::Unauthorized => e
            parse_response_for_error(e.response.body)
          end

          def parse_response_for_error(response)
            puts response if Omniship.debug
            JSON.parse(response)
          rescue StandardError
            {'error' => 'Cannot track Package'}
          end
        end
      end
    end
  end
end
