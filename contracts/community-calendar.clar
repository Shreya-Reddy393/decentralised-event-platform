;; Community Calendar Contract
;; Manages integrated community calendar with conflict resolution, ticketing, and feedback systems

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-unauthorized (err u202))
(define-constant err-invalid-amount (err u203))
(define-constant err-event-not-active (err u204))
(define-constant err-ticket-sold-out (err u205))
(define-constant err-ticket-already-claimed (err u206))
(define-constant err-invalid-date (err u207))
(define-constant err-schedule-conflict (err u208))
(define-constant err-feedback-already-submitted (err u209))
(define-constant err-event-not-completed (err u210))

;; Data Variables
(define-data-var calendar-entry-nonce uint u0)
(define-data-var ticket-id-nonce uint u0)
(define-data-var feedback-id-nonce uint u0)
(define-data-var max-tickets-per-user uint u5)
(define-data-var base-ticket-price uint u100)

;; Data Maps
(define-map calendar-entries
    uint
    {
        event-id: uint,
        title: (string-ascii 100),
        start-date: uint,
        end-date: uint,
        start-time: uint, ;; Minutes from midnight
        end-time: uint,
        venue-name: (string-ascii 100),
        organizer: principal,
        status: (string-ascii 20), ;; "scheduled", "ongoing", "completed", "cancelled"
        priority-level: uint, ;; 1-5, higher is more important
        category: (string-ascii 30),
        max-attendees: uint,
        current-attendees: uint
    })

(define-map time-slots
    { date: uint, start-time: uint, end-time: uint }
    {
        calendar-entry-id: uint,
        is-reserved: bool,
        reservation-type: (string-ascii 20) ;; "event", "maintenance", "blocked"
    })

(define-map tickets
    uint
    {
        calendar-entry-id: uint,
        holder: principal,
        purchase-price: uint,
        ticket-type: (string-ascii 20), ;; "regular", "vip", "early-bird", "community"
        is-used: bool,
        purchased-at: uint,
        access-level: uint ;; 1-3, different access permissions
    })

(define-map user-tickets
    { user: principal, calendar-entry-id: uint }
    { ticket-count: uint, total-spent: uint })

(define-map event-feedback
    uint
    {
        calendar-entry-id: uint,
        reviewer: principal,
        rating: uint, ;; 1-5 stars
        feedback-text: (string-ascii 500),
        improvement-suggestions: (string-ascii 300),
        would-attend-again: bool,
        submitted-at: uint,
        categories-rated: (list 5 uint) ;; venue, organization, content, timing, value
    })

(define-map event-analytics
    uint ;; calendar-entry-id
    {
        total-feedback: uint,
        average-rating: uint,
        attendance-rate: uint, ;; percentage
        revenue-generated: uint,
        repeat-attendee-rate: uint,
        improvement-score: uint
    })

(define-map user-attendance-history
    principal
    {
        events-attended: uint,
        total-feedback-given: uint,
        average-rating-given: uint,
        preferred-categories: (list 5 (string-ascii 30)),
        community-contribution-score: uint
    })

(define-map conflict-resolution
    { date: uint, time-slot: uint }
    {
        conflicting-events: (list 10 uint),
        resolution-method: (string-ascii 30), ;; "voting", "priority", "time-shift", "venue-change"
        resolved-by: principal,
        resolution-date: uint,
        final-schedule: (list 10 uint)
    })

;; Read-only functions
(define-read-only (get-calendar-entry (entry-id uint))
    (map-get? calendar-entries entry-id))

(define-read-only (get-ticket (ticket-id uint))
    (map-get? tickets ticket-id))

(define-read-only (get-user-tickets (user principal) (calendar-entry-id uint))
    (map-get? user-tickets { user: user, calendar-entry-id: calendar-entry-id }))

(define-read-only (get-event-feedback (feedback-id uint))
    (map-get? event-feedback feedback-id))

(define-read-only (get-event-analytics (calendar-entry-id uint))
    (map-get? event-analytics calendar-entry-id))

(define-read-only (get-user-attendance-history (user principal))
    (map-get? user-attendance-history user))

(define-read-only (check-time-slot-availability (date uint) (start-time uint) (end-time uint))
    (is-none (map-get? time-slots { date: date, start-time: start-time, end-time: end-time })))

(define-read-only (get-available-tickets (calendar-entry-id uint))
    (match (map-get? calendar-entries calendar-entry-id)
        entry (- (get max-attendees entry) (get current-attendees entry))
        u0))

(define-read-only (calculate-dynamic-ticket-price (calendar-entry-id uint))
    (match (map-get? calendar-entries calendar-entry-id)
        entry (let ((availability-ratio (/ (* (get current-attendees entry) u100) (get max-attendees entry))))
                   (if (<= availability-ratio u50)
                       (var-get base-ticket-price)
                       (+ (var-get base-ticket-price) (* availability-ratio u2))))
        (var-get base-ticket-price)))

;; Public functions

;; Schedule an event in the calendar
(define-public (schedule-event
    (event-id uint)
    (title (string-ascii 100))
    (start-date uint)
    (end-date uint)
    (start-time uint)
    (end-time uint)
    (venue-name (string-ascii 100))
    (max-attendees uint)
    (category (string-ascii 30))
    (priority-level uint))
    (let ((calendar-entry-id (+ (var-get calendar-entry-nonce) u1)))
        ;; Check for scheduling conflicts
        (asserts! (check-time-slot-availability start-date start-time end-time) err-schedule-conflict)
        (asserts! (<= start-date end-date) err-invalid-date)
        (asserts! (< start-time end-time) err-invalid-date)
        
        ;; Reserve the time slot
        (map-set time-slots { date: start-date, start-time: start-time, end-time: end-time }
            {
                calendar-entry-id: calendar-entry-id,
                is-reserved: true,
                reservation-type: "event"
            })
        
        ;; Create calendar entry
        (map-set calendar-entries calendar-entry-id
            {
                event-id: event-id,
                title: title,
                start-date: start-date,
                end-date: end-date,
                start-time: start-time,
                end-time: end-time,
                venue-name: venue-name,
                organizer: tx-sender,
                status: "scheduled",
                priority-level: priority-level,
                category: category,
                max-attendees: max-attendees,
                current-attendees: u0
            })
        
        (var-set calendar-entry-nonce calendar-entry-id)
        (ok calendar-entry-id)))

;; Purchase tickets for an event
(define-public (purchase-ticket (calendar-entry-id uint) (ticket-type (string-ascii 20)) (quantity uint))
    (let ((entry (unwrap! (map-get? calendar-entries calendar-entry-id) err-not-found))
          (available-tickets (get-available-tickets calendar-entry-id))
          (ticket-price (calculate-dynamic-ticket-price calendar-entry-id))
          (total-cost (* ticket-price quantity))
          (user-ticket-info (default-to { ticket-count: u0, total-spent: u0 }
                                        (map-get? user-tickets { user: tx-sender, calendar-entry-id: calendar-entry-id }))))
        
        ;; Validation checks
        (asserts! (is-eq (get status entry) "scheduled") err-event-not-active)
        (asserts! (>= available-tickets quantity) err-ticket-sold-out)
        (asserts! (<= (+ (get ticket-count user-ticket-info) quantity) (var-get max-tickets-per-user)) err-invalid-amount)
        
        ;; Create tickets inline to avoid recursion
        (let ((ticket-id (+ (var-get ticket-id-nonce) u1)))
            (map-set tickets ticket-id
                {
                    calendar-entry-id: calendar-entry-id,
                    holder: tx-sender,
                    purchase-price: ticket-price,
                    ticket-type: ticket-type,
                    is-used: false,
                    purchased-at: stacks-block-height,
                    access-level: (if (is-eq ticket-type "vip") u3 u1)
                })
            (var-set ticket-id-nonce ticket-id))
        
        ;; Update user ticket information
        (map-set user-tickets { user: tx-sender, calendar-entry-id: calendar-entry-id }
            {
                ticket-count: (+ (get ticket-count user-ticket-info) quantity),
                total-spent: (+ (get total-spent user-ticket-info) total-cost)
            })
        
        ;; Update event attendance count
        (map-set calendar-entries calendar-entry-id
            (merge entry { current-attendees: (+ (get current-attendees entry) quantity) }))
        
        (ok total-cost)))

;; Use a ticket to attend an event
(define-public (use-ticket (ticket-id uint))
    (let ((ticket (unwrap! (map-get? tickets ticket-id) err-not-found))
          (entry (unwrap! (map-get? calendar-entries (get calendar-entry-id ticket)) err-not-found)))
        (asserts! (is-eq (get holder ticket) tx-sender) err-unauthorized)
        (asserts! (not (get is-used ticket)) err-ticket-already-claimed)
        (asserts! (or (is-eq (get status entry) "scheduled")
                      (is-eq (get status entry) "ongoing")) err-event-not-active)
        
        ;; Mark ticket as used
        (map-set tickets ticket-id
            (merge ticket { is-used: true }))
        
        ;; Mark attendance
        (ok true)))

;; Submit feedback after attending an event
(define-public (submit-feedback
    (calendar-entry-id uint)
    (rating uint)
    (feedback-text (string-ascii 500))
    (improvement-suggestions (string-ascii 300))
    (would-attend-again bool)
    (categories-rated (list 5 uint)))
    (match (map-get? calendar-entries calendar-entry-id)
        entry
        (let ((feedback-id (+ (var-get feedback-id-nonce) u1))
              (user-has-ticket (is-some (map-get? user-tickets { user: tx-sender, calendar-entry-id: calendar-entry-id }))))
            
            ;; Validation checks
            (asserts! (is-eq (get status entry) "completed") err-event-not-completed)
            (asserts! user-has-ticket err-unauthorized)
            (asserts! (and (>= rating u1) (<= rating u5)) err-invalid-amount)
            (asserts! (is-none (map-get? event-feedback feedback-id)) err-feedback-already-submitted)
            
            ;; Create feedback entry
            (map-set event-feedback feedback-id
                {
                    calendar-entry-id: calendar-entry-id,
                    reviewer: tx-sender,
                    rating: rating,
                    feedback-text: feedback-text,
                    improvement-suggestions: improvement-suggestions,
                    would-attend-again: would-attend-again,
                    submitted-at: stacks-block-height,
                    categories-rated: categories-rated
                })
            
            (var-set feedback-id-nonce feedback-id)
            
            ;; Update analytics
            (update-event-analytics calendar-entry-id rating)
            (update-user-attendance-history tx-sender (get category entry))
            (ok feedback-id))
        err-not-found)

;; Complete an event and calculate analytics
(define-public (complete-event (calendar-entry-id uint))
    (let ((entry (unwrap! (map-get? calendar-entries calendar-entry-id) err-not-found)))
        (asserts! (is-eq (get organizer entry) tx-sender) err-unauthorized)
        (asserts! (is-eq (get status entry) "ongoing") err-event-not-active)
        
        ;; Update event status
        (map-set calendar-entries calendar-entry-id
            (merge entry { status: "completed" }))
        
        ;; Calculate final analytics
        (try! (calculate-final-analytics calendar-entry-id))
        (ok true)))

;; Resolve scheduling conflicts
(define-public (resolve-scheduling-conflict 
    (date uint) 
    (time-slot uint) 
    (resolution-method (string-ascii 30))
    (final-schedule (list 10 uint)))
    (let ((conflict-key { date: date, time-slot: time-slot }))
        ;; Only authorized users can resolve conflicts
        (asserts! (is-eq tx-sender contract-owner) err-unauthorized)
        
        (map-set conflict-resolution conflict-key
            {
                conflicting-events: final-schedule,
                resolution-method: resolution-method,
                resolved-by: tx-sender,
                resolution-date: stacks-block-height,
                final-schedule: final-schedule
            })
        (ok true)))

;; Private function to update event analytics
(define-private (update-event-analytics (calendar-entry-id uint) (new-rating uint))
    (let ((current-analytics (default-to
                              { total-feedback: u0, average-rating: u0, attendance-rate: u0,
                                revenue-generated: u0, repeat-attendee-rate: u0, improvement-score: u0 }
                              (map-get? event-analytics calendar-entry-id)))
          (new-feedback-count (+ (get total-feedback current-analytics) u1))
          (new-average-rating (/ (+ (* (get average-rating current-analytics) (get total-feedback current-analytics)) new-rating)
                                new-feedback-count)))
        
        (map-set event-analytics calendar-entry-id
            (merge current-analytics {
                total-feedback: new-feedback-count,
                average-rating: new-average-rating,
                improvement-score: (calculate-improvement-score new-average-rating new-feedback-count)
            }))
        (ok true)))

;; Private function to update user attendance history
(define-private (update-user-attendance-history (user principal) (category (string-ascii 30)))
    (let ((current-history (default-to
                           { events-attended: u0, total-feedback-given: u0, average-rating-given: u0,
                             preferred-categories: (list), community-contribution-score: u0 }
                           (map-get? user-attendance-history user))))
        
        (map-set user-attendance-history user
            (merge current-history {
                events-attended: (+ (get events-attended current-history) u1),
                community-contribution-score: (+ (get community-contribution-score current-history) u10)
            }))
        (ok true)))

;; Private function to calculate final analytics after event completion
(define-private (calculate-final-analytics (calendar-entry-id uint))
    (let ((entry (unwrap! (map-get? calendar-entries calendar-entry-id) err-not-found))
          (attendance-rate (/ (* (get current-attendees entry) u100) (get max-attendees entry)))
          (revenue (calculate-event-revenue calendar-entry-id)))
        
        (map-set event-analytics calendar-entry-id
            {
                total-feedback: u0, ;; Will be updated as feedback comes in
                average-rating: u0,
                attendance-rate: attendance-rate,
                revenue-generated: revenue,
                repeat-attendee-rate: u0, ;; Complex calculation for future implementation
                improvement-score: u0
            })
        (ok true)))

;; Private function to calculate event revenue
(define-private (calculate-event-revenue (calendar-entry-id uint))
    ;; Simplified calculation - in practice would sum all ticket purchases
    (let ((entry (unwrap! (map-get? calendar-entries calendar-entry-id) err-not-found)))
        (* (get current-attendees entry) (var-get base-ticket-price))))

;; Private function to calculate improvement score
(define-private (calculate-improvement-score (average-rating uint) (feedback-count uint))
    (+ (* average-rating u20) (* feedback-count u5)))

;; Admin functions
(define-public (set-max-tickets-per-user (new-max uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (var-set max-tickets-per-user new-max)
        (ok true)))

(define-public (set-base-ticket-price (new-price uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (var-set base-ticket-price new-price)
        (ok true)))

;; Get current nonce values
(define-read-only (get-current-calendar-entry-id)
    (var-get calendar-entry-nonce))

(define-read-only (get-current-ticket-id)
    (var-get ticket-id-nonce))

(define-read-only (get-current-feedback-id)
    (var-get feedback-id-nonce))
)

