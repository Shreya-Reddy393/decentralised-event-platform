;; Event Coordination Contract
;; Manages decentralised event planning with community input and democratic decision-making

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-amount (err u103))
(define-constant err-event-not-active (err u104))
(define-constant err-already-voted (err u105))
(define-constant err-voting-closed (err u106))
(define-constant err-insufficient-votes (err u107))
(define-constant err-resource-unavailable (err u108))
(define-constant err-resource-already-booked (err u109))

;; Data Variables
(define-data-var event-id-nonce uint u0)
(define-data-var resource-id-nonce uint u0)
(define-data-var venue-id-nonce uint u0)
(define-data-var minimum-votes-required uint u3)

;; Data Maps
(define-map events
    uint
    {
        title: (string-ascii 100),
        description: (string-ascii 500),
        organizer: principal,
        start-date: uint,
        end-date: uint,
        venue-id: (optional uint),
        status: (string-ascii 20), ;; "proposed", "approved", "rejected", "completed"
        required-resources: (list 10 uint),
        votes-for: uint,
        votes-against: uint,
        created-at: uint,
        budget-required: uint
    })

(define-map event-voters
    { event-id: uint, voter: principal }
    { voted: bool, vote-type: (string-ascii 10) })

(define-map resources
    uint
    {
        name: (string-ascii 50),
        description: (string-ascii 200),
        owner: principal,
        available: bool,
        category: (string-ascii 30),
        daily-rate: uint,
        booking-deposit: uint
    })

(define-map resource-bookings
    { resource-id: uint, event-id: uint }
    {
        booked-by: principal,
        start-date: uint,
        end-date: uint,
        deposit-paid: uint,
        status: (string-ascii 20) ;; "pending", "confirmed", "cancelled"
    })

(define-map venues
    uint
    {
        name: (string-ascii 100),
        location: (string-ascii 200),
        capacity: uint,
        owner: principal,
        available: bool,
        hourly-rate: uint,
        amenities: (list 10 (string-ascii 30))
    })

(define-map venue-bookings
    { venue-id: uint, date: uint }
    {
        event-id: uint,
        organizer: principal,
        hours-booked: uint,
        total-cost: uint
    })

(define-map user-reputation
    principal
    {
        events-organized: uint,
        successful-events: uint,
        community-votes: uint,
        reputation-score: uint
    })

;; Read-only functions
(define-read-only (get-event (event-id uint))
    (map-get? events event-id))

(define-read-only (get-resource (resource-id uint))
    (map-get? resources resource-id))

(define-read-only (get-venue (venue-id uint))
    (map-get? venues venue-id))

(define-read-only (get-user-reputation (user principal))
    (map-get? user-reputation user))

(define-read-only (has-user-voted (event-id uint) (voter principal))
    (is-some (map-get? event-voters { event-id: event-id, voter: voter })))

(define-read-only (get-resource-booking (resource-id uint) (event-id uint))
    (map-get? resource-bookings { resource-id: resource-id, event-id: event-id }))

(define-read-only (get-venue-booking (venue-id uint) (date uint))
    (map-get? venue-bookings { venue-id: venue-id, date: date }))

(define-read-only (calculate-reputation-score (events-organized uint) (successful-events uint) (community-votes uint))
    (+ (* events-organized u10) (* successful-events u25) (* community-votes u5)))

;; Public functions

;; Propose a new event
(define-public (propose-event 
    (title (string-ascii 100))
    (description (string-ascii 500))
    (start-date uint)
    (end-date uint)
    (budget-required uint)
    (required-resources (list 10 uint)))
    (let ((event-id (+ (var-get event-id-nonce) u1)))
        (map-set events event-id
            {
                title: title,
                description: description,
                organizer: tx-sender,
                start-date: start-date,
                end-date: end-date,
                venue-id: none,
                status: "proposed",
                required-resources: required-resources,
                votes-for: u0,
                votes-against: u0,
                created-at: stacks-block-height,
                budget-required: budget-required
            })
        (var-set event-id-nonce event-id)
        (ok event-id)))

;; Vote on an event proposal
(define-public (vote-on-event (event-id uint) (vote-for bool))
    (match (map-get? events event-id)
        event
        (begin
            (asserts! (is-eq (get status event) "proposed") err-voting-closed)
            (asserts! (not (has-user-voted event-id tx-sender)) err-already-voted)
            
            ;; Record the vote
            (map-set event-voters { event-id: event-id, voter: tx-sender }
                { voted: true, vote-type: (if vote-for "for" "against") })
            
            ;; Update vote counts
            (if vote-for
                (map-set events event-id
                    (merge event { votes-for: (+ (get votes-for event) u1) }))
                (map-set events event-id
                    (merge event { votes-against: (+ (get votes-against event) u1) })))
            
            ;; Update voter reputation and return
            (update-user-reputation tx-sender u0 u0 u1))
        err-not-found))

;; Finalize voting if threshold is met
(define-private (check-and-finalize-voting (event-id uint))
    (let ((event (unwrap! (map-get? events event-id) err-not-found))
          (total-votes (+ (get votes-for event) (get votes-against event)))
          (min-votes (var-get minimum-votes-required)))
        (if (>= total-votes min-votes)
            (let ((approved (> (get votes-for event) (get votes-against event))))
                (map-set events event-id
                    (merge event { status: (if approved "approved" "rejected") }))
                (ok approved))
            (ok false))))

;; Add a resource to the sharing pool
(define-public (add-resource
    (name (string-ascii 50))
    (description (string-ascii 200))
    (category (string-ascii 30))
    (daily-rate uint)
    (booking-deposit uint))
    (let ((resource-id (+ (var-get resource-id-nonce) u1)))
        (map-set resources resource-id
            {
                name: name,
                description: description,
                owner: tx-sender,
                available: true,
                category: category,
                daily-rate: daily-rate,
                booking-deposit: booking-deposit
            })
        (var-set resource-id-nonce resource-id)
        (ok resource-id)))

;; Book a resource for an event
(define-public (book-resource (resource-id uint) (event-id uint) (start-date uint) (end-date uint))
    (let ((resource (unwrap! (map-get? resources resource-id) err-not-found))
          (event (unwrap! (map-get? events event-id) err-not-found)))
        (asserts! (is-eq (get organizer event) tx-sender) err-unauthorized)
        (asserts! (is-eq (get status event) "approved") err-event-not-active)
        (asserts! (get available resource) err-resource-unavailable)
        (asserts! (is-none (map-get? resource-bookings { resource-id: resource-id, event-id: event-id }))
                  err-resource-already-booked)
        
        (map-set resource-bookings { resource-id: resource-id, event-id: event-id }
            {
                booked-by: tx-sender,
                start-date: start-date,
                end-date: end-date,
                deposit-paid: (get booking-deposit resource),
                status: "confirmed"
            })
        
        ;; Mark resource as temporarily unavailable
        (map-set resources resource-id
            (merge resource { available: false }))
        (ok true)))

;; Add a venue to the community network
(define-public (add-venue
    (name (string-ascii 100))
    (location (string-ascii 200))
    (capacity uint)
    (hourly-rate uint)
    (amenities (list 10 (string-ascii 30))))
    (let ((venue-id (+ (var-get venue-id-nonce) u1)))
        (map-set venues venue-id
            {
                name: name,
                location: location,
                capacity: capacity,
                owner: tx-sender,
                available: true,
                hourly-rate: hourly-rate,
                amenities: amenities
            })
        (var-set venue-id-nonce venue-id)
        (ok venue-id)))

;; Book a venue for an event
(define-public (book-venue (venue-id uint) (event-id uint) (date uint) (hours uint))
    (let ((venue (unwrap! (map-get? venues venue-id) err-not-found))
          (event (unwrap! (map-get? events event-id) err-not-found))
          (total-cost (* (get hourly-rate venue) hours)))
        (asserts! (is-eq (get organizer event) tx-sender) err-unauthorized)
        (asserts! (is-eq (get status event) "approved") err-event-not-active)
        (asserts! (get available venue) err-resource-unavailable)
        (asserts! (is-none (map-get? venue-bookings { venue-id: venue-id, date: date }))
                  err-resource-already-booked)
        
        (map-set venue-bookings { venue-id: venue-id, date: date }
            {
                event-id: event-id,
                organizer: tx-sender,
                hours-booked: hours,
                total-cost: total-cost
            })
        
        ;; Update event with venue information
        (map-set events event-id
            (merge event { venue-id: (some venue-id) }))
        (ok total-cost)))

;; Complete an event and update reputation
(define-public (complete-event (event-id uint))
    (let ((event (unwrap! (map-get? events event-id) err-not-found)))
        (asserts! (is-eq (get organizer event) tx-sender) err-unauthorized)
        (asserts! (is-eq (get status event) "approved") err-event-not-active)
        
        (map-set events event-id
            (merge event { status: "completed" }))
        
        ;; Update organizer reputation
        (update-user-reputation tx-sender u0 u1 u0)
        
        ;; Release booked resources
        (try! (release-event-resources event-id))
        (ok true)))

;; Private function to update user reputation
(define-private (update-user-reputation 
    (user principal) 
    (events-organized-increment uint) 
    (successful-events-increment uint) 
    (community-votes-increment uint))
    (let ((current-reputation (default-to 
                               { events-organized: u0, successful-events: u0, community-votes: u0, reputation-score: u0 }
                               (map-get? user-reputation user))))
        (let ((new-events-organized (+ (get events-organized current-reputation) events-organized-increment))
              (new-successful-events (+ (get successful-events current-reputation) successful-events-increment))
              (new-community-votes (+ (get community-votes current-reputation) community-votes-increment)))
            (map-set user-reputation user
                {
                    events-organized: new-events-organized,
                    successful-events: new-successful-events,
                    community-votes: new-community-votes,
                    reputation-score: (calculate-reputation-score new-events-organized new-successful-events new-community-votes)
                })
            (ok true))))

;; Private function to release resources after event completion
(define-private (release-event-resources (event-id uint))
    (let ((event (unwrap! (map-get? events event-id) err-not-found))
          (resource-list (get required-resources event)))
        ;; This is a simplified version - in practice, you'd iterate through all booked resources
        ;; and mark them as available again
        (ok true)))

;; Admin functions
(define-public (set-minimum-votes-required (new-minimum uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (var-set minimum-votes-required new-minimum)
        (ok true)))

;; Get current event ID nonce
(define-read-only (get-current-event-id)
    (var-get event-id-nonce))

;; Get current resource ID nonce
(define-read-only (get-current-resource-id)
    (var-get resource-id-nonce))

;; Get current venue ID nonce
(define-read-only (get-current-venue-id)
    (var-get venue-id-nonce))

