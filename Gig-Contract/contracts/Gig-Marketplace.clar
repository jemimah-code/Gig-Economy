;; Freelance Gig Agreement Smart Contract
;; A comprehensive platform for managing freelance work agreements

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-amount (err u103))
(define-constant err-already-exists (err u104))
(define-constant err-invalid-status (err u105))
(define-constant err-insufficient-funds (err u106))
(define-constant err-already-completed (err u107))
(define-constant err-milestone-not-found (err u108))
(define-constant err-dispute-active (err u109))
(define-constant err-invalid-rating (err u110))
(define-constant err-deadline-passed (err u111))
(define-constant err-invalid-milestone (err u112))
(define-constant err-empty-string (err u113))
(define-constant err-invalid-principal (err u114))

;; Data Variables
(define-data-var next-gig-id uint u1)
(define-data-var next-milestone-id uint u1)
(define-data-var platform-fee-percentage uint u250) ;; 2.5% represented as 250 (basis points)
(define-data-var dispute-fee uint u1000000) ;; 1 STX in microSTX
(define-data-var max-dispute-time uint u1008) ;; 1 week in blocks (~144 blocks/day)

;; Gig Status Types
(define-constant status-created u0)
(define-constant status-active u1)
(define-constant status-completed u2)
(define-constant status-cancelled u3)
(define-constant status-disputed u4)

;; Milestone Status Types
(define-constant milestone-pending u0)
(define-constant milestone-submitted u1)
(define-constant milestone-approved u2)
(define-constant milestone-rejected u3)

;; Data Maps
(define-map gigs
  uint
  {
    client: principal,
    freelancer: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    total-amount: uint,
    escrow-amount: uint,
    status: uint,
    created-at: uint,
    deadline: uint,
    completion-time: (optional uint),
    dispute-raised-at: (optional uint),
    dispute-resolver: (optional principal)
  }
)

(define-map milestones
  uint
  {
    gig-id: uint,
    milestone-id: uint,
    description: (string-ascii 200),
    amount: uint,
    status: uint,
    submitted-at: (optional uint),
    approved-at: (optional uint),
    deliverable-url: (optional (string-ascii 200))
  }
)

(define-map gig-milestones
  uint
  (list 20 uint)
)

(define-map user-ratings
  { user: principal, rater: principal, gig-id: uint }
  { rating: uint, comment: (string-ascii 300) }
)

(define-map user-stats
  principal
  {
    total-gigs: uint,
    completed-gigs: uint,
    total-rating: uint,
    rating-count: uint,
    total-earned: uint,
    total-spent: uint
  }
)

(define-map disputes
  uint
  {
    raised-by: principal,
    reason: (string-ascii 300),
    proposed-resolution: (string-ascii 300),
    resolved: bool,
    resolution: (optional (string-ascii 300)),
    resolved-by: (optional principal),
    resolved-at: (optional uint)
  }
)

(define-map authorized-resolvers principal bool)

;; Private Functions

(define-private (get-platform-fee (amount uint))
  (/ (* amount (var-get platform-fee-percentage)) u10000)
)

(define-private (update-user-stats (user principal) (earned uint) (spent uint) (completed bool))
  (let (
    (current-stats (default-to 
      { total-gigs: u0, completed-gigs: u0, total-rating: u0, rating-count: u0, total-earned: u0, total-spent: u0 }
      (map-get? user-stats user)
    ))
  )
    (map-set user-stats user {
      total-gigs: (+ (get total-gigs current-stats) u1),
      completed-gigs: (if completed (+ (get completed-gigs current-stats) u1) (get completed-gigs current-stats)),
      total-rating: (get total-rating current-stats),
      rating-count: (get rating-count current-stats),
      total-earned: (+ (get total-earned current-stats) earned),
      total-spent: (+ (get total-spent current-stats) spent)
    })
  )
)

(define-private (calculate-reputation (user principal))
  (let (
    (stats (map-get? user-stats user))
  )
    (match stats
      user-data (if (> (get rating-count user-data) u0)
                   (/ (* (get total-rating user-data) u100) (get rating-count user-data))
                   u0)
      u0
    )
  )
)

(define-private (is-valid-string (str (string-ascii 500)))
  (> (len str) u0)
)

(define-private (is-valid-short-string (str (string-ascii 300)))
  (> (len str) u0)
)

(define-private (is-valid-medium-string (str (string-ascii 200)))
  (> (len str) u0)
)

(define-private (is-valid-title (str (string-ascii 100)))
  (> (len str) u0)
)

(define-private (is-valid-comment (str (string-ascii 300)))
  ;; Comments can be empty, so we just check it's a valid string
  (<= (len str) u300)
)

;; Public Functions

;; Initialize contract with authorized resolvers
(define-public (initialize)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set authorized-resolvers contract-owner true)
    (ok true)
  )
)

;; Create a new gig
(define-public (create-gig 
  (freelancer principal) 
  (title (string-ascii 100)) 
  (description (string-ascii 500)) 
  (total-amount uint) 
  (deadline uint)
)
  (let (
    (gig-id (var-get next-gig-id))
    (current-block stacks-block-height)
    (validated-title (begin (asserts! (is-valid-title title) err-empty-string) title))
    (validated-description (begin (asserts! (is-valid-string description) err-empty-string) description))
  )
    (asserts! (> total-amount u0) err-invalid-amount)
    (asserts! (> deadline current-block) err-deadline-passed)
    (asserts! (not (is-eq tx-sender freelancer)) err-unauthorized)
    
    (try! (stx-transfer? total-amount tx-sender (as-contract tx-sender)))
    
    (map-set gigs gig-id {
      client: tx-sender,
      freelancer: freelancer,
      title: validated-title,
      description: validated-description,
      total-amount: total-amount,
      escrow-amount: total-amount,
      status: status-created,
      created-at: current-block,
      deadline: deadline,
      completion-time: none,
      dispute-raised-at: none,
      dispute-resolver: none
    })
    
    (var-set next-gig-id (+ gig-id u1))
    (update-user-stats tx-sender u0 total-amount false)
    
    (print {
      event: "gig-created",
      gig-id: gig-id,
      client: tx-sender,
      freelancer: freelancer,
      amount: total-amount
    })
    
    (ok gig-id)
  )
)

;; Accept a gig (freelancer accepts the work)
(define-public (accept-gig (gig-id uint))
  (let (
    (gig (unwrap! (map-get? gigs gig-id) err-not-found))
  )
    (asserts! (is-eq tx-sender (get freelancer gig)) err-unauthorized)
    (asserts! (is-eq (get status gig) status-created) err-invalid-status)
    
    (map-set gigs gig-id (merge gig { status: status-active }))
    
    (print {
      event: "gig-accepted",
      gig-id: gig-id,
      freelancer: tx-sender
    })
    
    (ok true)
  )
)

;; Add milestone to a gig
(define-public (add-milestone 
  (gig-id uint) 
  (description (string-ascii 200)) 
  (amount uint)
)
  (let (
    (gig (unwrap! (map-get? gigs gig-id) err-not-found))
    (milestone-id (var-get next-milestone-id))
    (current-milestones (default-to (list) (map-get? gig-milestones gig-id)))
    (validated-description (begin (asserts! (is-valid-medium-string description) err-empty-string) description))
  )
    (asserts! (is-eq tx-sender (get client gig)) err-unauthorized)
    (asserts! (or (is-eq (get status gig) status-created) (is-eq (get status gig) status-active)) err-invalid-status)
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (<= (len current-milestones) u19) err-invalid-milestone)
    
    (map-set milestones milestone-id {
      gig-id: gig-id,
      milestone-id: milestone-id,
      description: validated-description,
      amount: amount,
      status: milestone-pending,
      submitted-at: none,
      approved-at: none,
      deliverable-url: none
    })
    
    (map-set gig-milestones gig-id (unwrap! (as-max-len? (append current-milestones milestone-id) u20) err-invalid-milestone))
    (var-set next-milestone-id (+ milestone-id u1))
    
    (print {
      event: "milestone-added",
      gig-id: gig-id,
      milestone-id: milestone-id,
      amount: amount
    })
    
    (ok milestone-id)
  )
)

;; Submit milestone deliverable
(define-public (submit-milestone 
  (milestone-id uint) 
  (deliverable-url (string-ascii 200))
)
  (let (
    (milestone (unwrap! (map-get? milestones milestone-id) err-milestone-not-found))
    (gig (unwrap! (map-get? gigs (get gig-id milestone)) err-not-found))
    (validated-url (begin (asserts! (is-valid-medium-string deliverable-url) err-empty-string) deliverable-url))
  )
    (asserts! (is-eq tx-sender (get freelancer gig)) err-unauthorized)
    (asserts! (is-eq (get status milestone) milestone-pending) err-invalid-status)
    (asserts! (is-eq (get status gig) status-active) err-invalid-status)
    
    (map-set milestones milestone-id (merge milestone {
      status: milestone-submitted,
      submitted-at: (some stacks-block-height),
      deliverable-url: (some validated-url)
    }))
    
    (print {
      event: "milestone-submitted",
      milestone-id: milestone-id,
      gig-id: (get gig-id milestone),
      deliverable-url: validated-url
    })
    
    (ok true)
  )
)

;; Approve milestone and release payment
(define-public (approve-milestone (milestone-id uint))
  (let (
    (milestone (unwrap! (map-get? milestones milestone-id) err-milestone-not-found))
    (gig (unwrap! (map-get? gigs (get gig-id milestone)) err-not-found))
    (platform-fee (get-platform-fee (get amount milestone)))
    (freelancer-payment (- (get amount milestone) platform-fee))
  )
    (asserts! (is-eq tx-sender (get client gig)) err-unauthorized)
    (asserts! (is-eq (get status milestone) milestone-submitted) err-invalid-status)
    (asserts! (is-eq (get status gig) status-active) err-invalid-status)
    
    ;; Transfer payment to freelancer and platform fee to contract owner
    (try! (as-contract (stx-transfer? freelancer-payment tx-sender (get freelancer gig))))
    (try! (as-contract (stx-transfer? platform-fee tx-sender contract-owner)))
    
    ;; Update milestone status
    (map-set milestones milestone-id (merge milestone {
      status: milestone-approved,
      approved-at: (some stacks-block-height)
    }))
    
    ;; Update gig escrow amount
    (map-set gigs (get gig-id milestone) (merge gig {
      escrow-amount: (- (get escrow-amount gig) (get amount milestone))
    }))
    
    ;; Update user stats
    (update-user-stats (get freelancer gig) freelancer-payment u0 false)
    
    (print {
      event: "milestone-approved",
      milestone-id: milestone-id,
      gig-id: (get gig-id milestone),
      amount-paid: freelancer-payment,
      platform-fee: platform-fee
    })
    
    (ok true)
  )
)

;; Reject milestone
(define-public (reject-milestone 
  (milestone-id uint) 
  (reason (string-ascii 300))
)
  (let (
    (milestone (unwrap! (map-get? milestones milestone-id) err-milestone-not-found))
    (gig (unwrap! (map-get? gigs (get gig-id milestone)) err-not-found))
    (validated-reason (begin (asserts! (is-valid-short-string reason) err-empty-string) reason))
  )
    (asserts! (is-eq tx-sender (get client gig)) err-unauthorized)
    (asserts! (is-eq (get status milestone) milestone-submitted) err-invalid-status)
    
    (map-set milestones milestone-id (merge milestone {
      status: milestone-rejected
    }))
    
    (print {
      event: "milestone-rejected",
      milestone-id: milestone-id,
      gig-id: (get gig-id milestone),
      reason: validated-reason
    })
    
    (ok true)
  )
)

;; Complete gig
(define-public (complete-gig (gig-id uint))
  (let (
    (gig (unwrap! (map-get? gigs gig-id) err-not-found))
    (remaining-amount (get escrow-amount gig))
    (platform-fee (get-platform-fee remaining-amount))
    (freelancer-payment (- remaining-amount platform-fee))
  )
    (asserts! (is-eq tx-sender (get client gig)) err-unauthorized)
    (asserts! (is-eq (get status gig) status-active) err-invalid-status)
    
    ;; Release remaining escrow to freelancer
    (if (> remaining-amount u0)
      (begin
        (try! (as-contract (stx-transfer? freelancer-payment tx-sender (get freelancer gig))))
        (try! (as-contract (stx-transfer? platform-fee tx-sender contract-owner)))
      )
      true
    )
    
    (map-set gigs gig-id (merge gig {
      status: status-completed,
      completion-time: (some stacks-block-height),
      escrow-amount: u0
    }))
    
    ;; Update user stats
    (update-user-stats (get freelancer gig) freelancer-payment u0 true)
    
    (print {
      event: "gig-completed",
      gig-id: gig-id,
      final-payment: freelancer-payment
    })
    
    (ok true)
  )
)

;; Cancel gig (before acceptance or by mutual agreement)
(define-public (cancel-gig (gig-id uint))
  (let (
    (gig (unwrap! (map-get? gigs gig-id) err-not-found))
  )
    (asserts! (or 
      (and (is-eq tx-sender (get client gig)) (is-eq (get status gig) status-created))
      (is-eq tx-sender contract-owner)
    ) err-unauthorized)
    
    ;; Refund escrow to client
    (try! (as-contract (stx-transfer? (get escrow-amount gig) tx-sender (get client gig))))
    
    (map-set gigs gig-id (merge gig {
      status: status-cancelled,
      escrow-amount: u0
    }))
    
    (print {
      event: "gig-cancelled",
      gig-id: gig-id,
      refund-amount: (get escrow-amount gig)
    })
    
    (ok true)
  )
)

;; Raise dispute
(define-public (raise-dispute 
  (gig-id uint) 
  (reason (string-ascii 300)) 
  (proposed-resolution (string-ascii 300))
)
  (let (
    (gig (unwrap! (map-get? gigs gig-id) err-not-found))
    (validated-reason (begin (asserts! (is-valid-short-string reason) err-empty-string) reason))
    (validated-resolution (begin (asserts! (is-valid-short-string proposed-resolution) err-empty-string) proposed-resolution))
  )
    (asserts! (or (is-eq tx-sender (get client gig)) (is-eq tx-sender (get freelancer gig))) err-unauthorized)
    (asserts! (is-eq (get status gig) status-active) err-invalid-status)
    (asserts! (is-none (get dispute-raised-at gig)) err-dispute-active)
    
    ;; Require dispute fee
    (try! (stx-transfer? (var-get dispute-fee) tx-sender (as-contract tx-sender)))
    
    (map-set gigs gig-id (merge gig {
      status: status-disputed,
      dispute-raised-at: (some stacks-block-height)
    }))
    
    (map-set disputes gig-id {
      raised-by: tx-sender,
      reason: validated-reason,
      proposed-resolution: validated-resolution,
      resolved: false,
      resolution: none,
      resolved-by: none,
      resolved-at: none
    })
    
    (print {
      event: "dispute-raised",
      gig-id: gig-id,
      raised-by: tx-sender,
      reason: validated-reason
    })
    
    (ok true)
  )
)

;; Resolve dispute (authorized resolvers only)
(define-public (resolve-dispute 
  (gig-id uint) 
  (client-refund-percentage uint) 
  (resolution (string-ascii 300))
)
  (let (
    (gig (unwrap! (map-get? gigs gig-id) err-not-found))
    (dispute (unwrap! (map-get? disputes gig-id) err-not-found))
    (escrow-amount (get escrow-amount gig))
    (client-refund (/ (* escrow-amount client-refund-percentage) u100))
    (freelancer-payment (- escrow-amount client-refund))
    (validated-resolution (begin (asserts! (is-valid-short-string resolution) err-empty-string) resolution))
  )
    (asserts! (default-to false (map-get? authorized-resolvers tx-sender)) err-unauthorized)
    (asserts! (is-eq (get status gig) status-disputed) err-invalid-status)
    (asserts! (not (get resolved dispute)) err-already-completed)
    (asserts! (<= client-refund-percentage u100) err-invalid-amount)
    
    ;; Distribute funds according to resolution
    (if (> client-refund u0)
      (try! (as-contract (stx-transfer? client-refund tx-sender (get client gig))))
      true
    )
    
    (if (> freelancer-payment u0)
      (try! (as-contract (stx-transfer? freelancer-payment tx-sender (get freelancer gig))))
      true
    )
    
    ;; Update gig and dispute status
    (map-set gigs gig-id (merge gig {
      status: status-completed,
      completion-time: (some stacks-block-height),
      escrow-amount: u0,
      dispute-resolver: (some tx-sender)
    }))
    
    (map-set disputes gig-id (merge dispute {
      resolved: true,
      resolution: (some validated-resolution),
      resolved-by: (some tx-sender),
      resolved-at: (some stacks-block-height)
    }))
    
    (print {
      event: "dispute-resolved",
      gig-id: gig-id,
      resolver: tx-sender,
      client-refund: client-refund,
      freelancer-payment: freelancer-payment
    })
    
    (ok true)
  )
)

;; Rate user after gig completion
(define-public (rate-user 
  (gig-id uint) 
  (user principal) 
  (rating uint) 
  (comment (string-ascii 300))
)
  (let (
    (gig (unwrap! (map-get? gigs gig-id) err-not-found))
    (user-stats-data (default-to 
      { total-gigs: u0, completed-gigs: u0, total-rating: u0, rating-count: u0, total-earned: u0, total-spent: u0 }
      (map-get? user-stats user)
    ))
    ;; Validate comment (can be empty but must be valid string)
    (validated-comment (begin (asserts! (is-valid-comment comment) err-invalid-amount) comment))
  )
    (asserts! (is-eq (get status gig) status-completed) err-invalid-status)
    (asserts! (or 
      (and (is-eq tx-sender (get client gig)) (is-eq user (get freelancer gig)))
      (and (is-eq tx-sender (get freelancer gig)) (is-eq user (get client gig)))
    ) err-unauthorized)
    (asserts! (and (>= rating u1) (<= rating u5)) err-invalid-rating)
    
    ;; Check if rating already exists
    (asserts! (is-none (map-get? user-ratings { user: user, rater: tx-sender, gig-id: gig-id })) err-already-exists)
    
    (map-set user-ratings { user: user, rater: tx-sender, gig-id: gig-id } {
      rating: rating,
      comment: validated-comment
    })
    
    ;; Update user stats with new rating
    (map-set user-stats user (merge user-stats-data {
      total-rating: (+ (get total-rating user-stats-data) rating),
      rating-count: (+ (get rating-count user-stats-data) u1)
    }))
    
    (print {
      event: "user-rated",
      gig-id: gig-id,
      rated-user: user,
      rater: tx-sender,
      rating: rating
    })
    
    (ok true)
  )
)

;; Admin Functions

;; Add authorized resolver
(define-public (add-resolver (resolver principal))
  (let (
    (validated-resolver (begin 
      (asserts! (not (is-eq resolver contract-owner)) err-already-exists)
      (asserts! (is-none (map-get? authorized-resolvers resolver)) err-already-exists)
      resolver
    ))
  )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set authorized-resolvers validated-resolver true)
    (ok true)
  )
)

;; Remove authorized resolver
(define-public (remove-resolver (resolver principal))
  (let (
    (validated-resolver (begin 
      (asserts! (not (is-eq resolver contract-owner)) err-unauthorized)
      (asserts! (is-some (map-get? authorized-resolvers resolver)) err-not-found)
      resolver
    ))
  )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-delete authorized-resolvers validated-resolver)
    (ok true)
  )
)

;; Update platform fee
(define-public (set-platform-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-fee u1000) err-invalid-amount) ;; Max 10%
    (var-set platform-fee-percentage new-fee)
    (ok true)
  )
)

;; Update dispute fee
(define-public (set-dispute-fee (new-fee uint))
  (let (
    (validated-fee (begin 
      (asserts! (> new-fee u0) err-invalid-amount)
      (asserts! (<= new-fee u100000000) err-invalid-amount) ;; Max 100 STX
      new-fee
    ))
  )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set dispute-fee validated-fee)
    (ok true)
  )
)

;; Read-only Functions

(define-read-only (get-gig (gig-id uint))
  (map-get? gigs gig-id)
)

(define-read-only (get-milestone (milestone-id uint))
  (map-get? milestones milestone-id)
)

(define-read-only (get-gig-milestones (gig-id uint))
  (map-get? gig-milestones gig-id)
)

(define-read-only (get-user-stats (user principal))
  (map-get? user-stats user)
)

(define-read-only (get-user-reputation (user principal))
  (calculate-reputation user)
)

(define-read-only (get-dispute (gig-id uint))
  (map-get? disputes gig-id)
)

(define-read-only (get-rating (user principal) (rater principal) (gig-id uint))
  (map-get? user-ratings { user: user, rater: rater, gig-id: gig-id })
)

(define-read-only (is-authorized-resolver (resolver principal))
  (default-to false (map-get? authorized-resolvers resolver))
)

(define-read-only (get-platform-fee-percentage)
  (var-get platform-fee-percentage)
)

(define-read-only (get-dispute-fee)
  (var-get dispute-fee)
)

(define-read-only (get-contract-balance)
  (stx-get-balance (as-contract tx-sender))
)