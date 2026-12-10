module Omniship
  module USPS
    module Track
      class Package < Omniship::Base
        # https://postalpro.usps.com/product-tracking-and-reporting/scan-events-descriptions
        HAS_LEFT_CODES = [
          "SF", # UNDOCUMENTED but seems to be "Acceptance" (Departed Post Office)
          "03", # Accept or Pickup (by carrier)
          "10", # Processed
          "80", # Picked Up by Shipping Partner
          "81", # Arrived Shipping Partner Facility
          "82", # Departed Shipping Partner Facility
          "16", # Available for Returns Agent
          "MR", # UNDOCUMENTED Picked Up and Processed by Agent
          "OF", # When a mailpiece receives the physical scan "arrival at unit"
          "DX", # If no delivery scan made 14 hours after OF status. (Awaiting Delivery Scan)
          "07", # Arrival at Unit
          "PC", # Sorting / Processing Complete - After a mailpiece receives the "07 Arrival at Unit" scan
          "OA"  # Origin Acceptance (accepted at origin sort facility, Start the Clock event)
        ].freeze

        HAS_ARRIVED_CODES = [
          "01", # Delivered*
          "17", # Picked Up By Agent, Tendered to Returns Agent
          "MR", # UNDOCUMENTED Picked Up and Processed by Agent
          "43"  # Picked Up (at postal facility or smart parcel locker)
        ].freeze

        def tracking_number
          root['trackingNumber']
        end

        def activity
          @activity ||= root['trackingEvents'].map do |event|
            Activity.new(event)
          end
        end

        # this is actually an indicator that the the package has been scanned by USPS ANYWHERE
        def has_left?
          has_arrived? ||
            activity.any? { |a| HAS_LEFT_CODES.include?(a.code) }
        end

        # delivered or ready for pickup at post office, or Notice Left
        def has_arrived?
          activity.any? { |a| HAS_ARRIVED_CODES.include?(a.code) }
        end

        def scheduled_delivery
          Omniship::USPS.parse_timestamp(root.dig('deliveryDateExpectation', 'expectedDeliveryDate'), nil) ||
            Omniship::USPS.parse_timestamp(root.dig('deliveryDateExpectation', 'guaranteedDeliveryDate'), nil) ||
            delivered_at
        end

        # actual delivery timestamp, distinct from the estimated scheduled_delivery
        def delivered_at
          delivered_event&.timestamp
        end

        def proof_of_delivery
          return unless delivered_event

          pod = ProofOfDelivery.new(delivered_event.root)
          pod if pod.received_by
        end

        private

        def delivered_event
          return unless has_arrived?

          activity.find { |a| HAS_ARRIVED_CODES.include?(a.code) }
        end
      end
    end
  end
end
