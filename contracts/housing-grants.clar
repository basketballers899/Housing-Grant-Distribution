;; Housing Grant Distribution Smart Contract
;; A decentralized system for managing housing grant applications and distributions

;; Error constants
(define-constant ERR-NOT-AUTHORIZED (err u1000))
(define-constant ERR-GRANT-NOT-FOUND (err u1001))
(define-constant ERR-INSUFFICIENT-FUNDS (err u1002))
(define-constant ERR-ALREADY-APPLIED (err u1003))
(define-constant ERR-INVALID-AMOUNT (err u1004))
(define-constant ERR-GRANT-ALREADY-APPROVED (err u1005))
(define-constant ERR-GRANT-NOT-APPROVED (err u1006))
(define-constant ERR-INVALID-STATUS (err u1007))
(define-constant ERR-RECIPIENT-MISMATCH (err u1008))

;; Grant status constants
(define-constant STATUS-PENDING u0)
(define-constant STATUS-APPROVED u1)
(define-constant STATUS-REJECTED u2)
(define-constant STATUS-DISTRIBUTED u3)
(define-constant STATUS-ESCROWED u4)

;; Contract owner
(define-data-var contract-owner principal tx-sender)

;; Total grants fund
(define-data-var total-grant-fund uint u0)

;; Grant application counter
(define-data-var grant-counter uint u0)

;; Grant applications map
(define-map grant-applications
  uint
  {
    applicant: principal,
    amount: uint,
    purpose: (string-ascii 500),
    status: uint,
    timestamp: uint,
    approved-by: (optional principal),
    distributed-at: (optional uint),
  }
)

;; User application tracking
(define-map user-applications
  principal
  uint
)

;; Grant approvers list
(define-map approved-reviewers
  principal
  bool
)

;; Monthly grant limits per user
(define-map monthly-grant-limits
  principal
  uint
)

;; Events
(define-private (emit-grant-applied
    (grant-id uint)
    (applicant principal)
    (amount uint)
  )
  (print {
    event: "grant-applied",
    grant-id: grant-id,
    applicant: applicant,
    amount: amount,
  })
)

(define-private (emit-grant-approved
    (grant-id uint)
    (approver principal)
  )
  (print {
    event: "grant-approved",
    grant-id: grant-id,
    approver: approver,
  })
)

(define-private (emit-grant-distributed
    (grant-id uint)
    (amount uint)
  )
  (print {
    event: "grant-distributed",
    grant-id: grant-id,
    amount: amount,
  })
)

;; Initialize contract with owner as first approver
(map-set approved-reviewers tx-sender true)

;; Read-only functions

(define-read-only (get-contract-owner)
  (var-get contract-owner)
)

(define-read-only (get-total-grant-fund)
  (var-get total-grant-fund)
)

(define-read-only (get-grant-details (grant-id uint))
  (map-get? grant-applications grant-id)
)

(define-read-only (get-user-application (user principal))
  (map-get? user-applications user)
)

(define-read-only (is-approved-reviewer (reviewer principal))
  (default-to false (map-get? approved-reviewers reviewer))
)

(define-read-only (get-monthly-limit (user principal))
  (default-to u10000 (map-get? monthly-grant-limits user))
)

(define-read-only (get-grant-counter)
  (var-get grant-counter)
)

;; Administrative functions

(define-public (set-contract-owner (new-owner principal))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-NOT-AUTHORIZED)
    (var-set contract-owner new-owner)
    (ok true)
  )
)

(define-public (add-approved-reviewer (reviewer principal))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-NOT-AUTHORIZED)
    (map-set approved-reviewers reviewer true)
    (ok true)
  )
)

(define-public (remove-approved-reviewer (reviewer principal))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-NOT-AUTHORIZED)
    (map-delete approved-reviewers reviewer)
    (ok true)
  )
)

(define-public (set-monthly-limit
    (user principal)
    (limit uint)
  )
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-NOT-AUTHORIZED)
    (asserts! (> limit u0) ERR-INVALID-AMOUNT)
    (map-set monthly-grant-limits user limit)
    (ok true)
  )
)

;; Funding functions

(define-public (deposit-to-grant-fund (amount uint))
  (begin
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (var-set total-grant-fund (+ (var-get total-grant-fund) amount))
    (ok true)
  )
)

;; Core grant functions

(define-public (apply-for-grant
    (amount uint)
    (purpose (string-ascii 500))
  )
  (let (
      (current-counter (var-get grant-counter))
      (new-grant-id (+ current-counter u1))
      (user-limit (get-monthly-limit tx-sender))
    )
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (asserts! (<= amount user-limit) ERR-INVALID-AMOUNT)
    (asserts! (is-none (map-get? user-applications tx-sender))
      ERR-ALREADY-APPLIED
    )

    (map-set grant-applications new-grant-id {
      applicant: tx-sender,
      amount: amount,
      purpose: purpose,
      status: STATUS-PENDING,
      timestamp: stacks-block-height,
      approved-by: none,
      distributed-at: none,
    })

    (map-set user-applications tx-sender new-grant-id)
    (var-set grant-counter new-grant-id)

    (emit-grant-applied new-grant-id tx-sender amount)
    (ok new-grant-id)
  )
)

(define-public (approve-grant (grant-id uint))
  (let ((grant-data (unwrap! (map-get? grant-applications grant-id) ERR-GRANT-NOT-FOUND)))
    (asserts! (is-approved-reviewer tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status grant-data) STATUS-PENDING) ERR-INVALID-STATUS)
    (asserts! (<= (get amount grant-data) (var-get total-grant-fund))
      ERR-INSUFFICIENT-FUNDS
    )

    (map-set grant-applications grant-id
      (merge grant-data {
        status: STATUS-APPROVED,
        approved-by: (some tx-sender),
      })
    )

    (emit-grant-approved grant-id tx-sender)
    (ok true)
  )
)

(define-public (reject-grant (grant-id uint))
  (let ((grant-data (unwrap! (map-get? grant-applications grant-id) ERR-GRANT-NOT-FOUND)))
    (asserts! (is-approved-reviewer tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status grant-data) STATUS-PENDING) ERR-INVALID-STATUS)

    (map-set grant-applications grant-id
      (merge grant-data {
        status: STATUS-REJECTED,
        approved-by: (some tx-sender),
      })
    )

    ;; Remove user application tracking to allow reapplication
    (map-delete user-applications (get applicant grant-data))
    (ok true)
  )
)

(define-public (distribute-grant (grant-id uint))
  (let (
      (grant-data (unwrap! (map-get? grant-applications grant-id) ERR-GRANT-NOT-FOUND))
      (amount (get amount grant-data))
      (recipient (get applicant grant-data))
    )
    (asserts! (is-approved-reviewer tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status grant-data) STATUS-APPROVED)
      ERR-GRANT-NOT-APPROVED
    )
    (asserts! (<= amount (var-get total-grant-fund)) ERR-INSUFFICIENT-FUNDS)

    ;; Transfer grant amount to recipient
    (try! (as-contract (stx-transfer? amount tx-sender recipient)))

    ;; Update grant fund
    (var-set total-grant-fund (- (var-get total-grant-fund) amount))

    ;; Update grant status
    (map-set grant-applications grant-id
      (merge grant-data {
        status: STATUS-DISTRIBUTED,
        distributed-at: (some stacks-block-height),
      })
    )

    ;; Remove user application tracking to allow future applications
    (map-delete user-applications recipient)

    (emit-grant-distributed grant-id amount)
    (ok true)
  )
)

;; NEW INDEPENDENT FEATURE: Grant Impact Tracking System
;; This feature allows tracking and rating the impact of distributed grants

;; Impact tracking data structures
(define-map grant-impact-reports
  uint ;; grant-id
  {
    reported-by: principal,
    impact-score: uint, ;; 1-10 scale
    description: (string-ascii 500),
    evidence-hash: (string-ascii 64), ;; IPFS hash or similar
    verified: bool,
    report-timestamp: uint,
  }
)

(define-map user-impact-scores
  principal
  uint
)

;; Impact verification system
(define-public (submit-impact-report
    (grant-id uint)
    (impact-score uint)
    (description (string-ascii 500))
    (evidence-hash (string-ascii 64))
  )
  (let ((grant-data (unwrap! (map-get? grant-applications grant-id) ERR-GRANT-NOT-FOUND)))
    (asserts! (is-eq tx-sender (get applicant grant-data)) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status grant-data) STATUS-DISTRIBUTED)
      ERR-INVALID-STATUS
    )
    (asserts! (and (>= impact-score u1) (<= impact-score u10)) ERR-INVALID-AMOUNT)

    (map-set grant-impact-reports grant-id {
      reported-by: tx-sender,
      impact-score: impact-score,
      description: description,
      evidence-hash: evidence-hash,
      verified: false,
      report-timestamp: stacks-block-height,
    })

    (print {
      event: "impact-report-submitted",
      grant-id: grant-id,
      score: impact-score,
    })
    (ok true)
  )
)

(define-public (verify-impact-report (grant-id uint))
  (let (
      (impact-report (unwrap! (map-get? grant-impact-reports grant-id) ERR-GRANT-NOT-FOUND))
      (reported-by (get reported-by impact-report))
      (impact-score (get impact-score impact-report))
    )
    (asserts! (is-approved-reviewer tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (not (get verified impact-report)) ERR-INVALID-STATUS)

    ;; Mark report as verified
    (map-set grant-impact-reports grant-id
      (merge impact-report { verified: true })
    )

    ;; Update user's cumulative impact score
    (let (
        (current-score (default-to u0 (map-get? user-impact-scores reported-by)))
        (new-score (+ current-score impact-score))
      )
      (map-set user-impact-scores reported-by new-score)
    )

    (print {
      event: "impact-report-verified",
      grant-id: grant-id,
      user: reported-by,
    })
    (ok true)
  )
)

;; Impact tracking read-only functions
(define-read-only (get-impact-report (grant-id uint))
  (map-get? grant-impact-reports grant-id)
)

(define-read-only (get-user-impact-score (user principal))
  (default-to u0 (map-get? user-impact-scores user))
)

(define-read-only (calculate-user-trust-level (user principal))
  (let ((impact-score (get-user-impact-score user)))
    (if (<= impact-score u10)
      u1 ;; Basic level
      (if (<= impact-score u25)
        u2 ;; Trusted level
        (if (<= impact-score u50)
          u3 ;; Premium level
          u4 ;; Elite level
        )
      )
    )
  )
)

;; Enhanced grant limits based on trust level
(define-public (get-enhanced-grant-limit (user principal))
  (let (
      (base-limit (get-monthly-limit user))
      (trust-level (calculate-user-trust-level user))
    )
    (ok (* base-limit trust-level))
  )
)

(define-map grant-escrows
  uint
  {
    amount: uint,
    recipient: principal,
    expires-at: uint,
    created-by: principal,
  }
)

(define-read-only (get-escrow (grant-id uint))
  (map-get? grant-escrows grant-id)
)

(define-public (open-escrow
    (grant-id uint)
    (expires-at uint)
  )
  (let (
      (grant-data (unwrap! (map-get? grant-applications grant-id) ERR-GRANT-NOT-FOUND))
      (amount (get amount grant-data))
      (recipient (get applicant grant-data))
    )
    (asserts! (is-approved-reviewer tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status grant-data) STATUS-APPROVED) ERR-INVALID-STATUS)
    (asserts! (is-none (map-get? grant-escrows grant-id)) ERR-INVALID-STATUS)
    (asserts! (> expires-at stacks-block-height) ERR-INVALID-STATUS)
    (asserts! (<= amount (var-get total-grant-fund)) ERR-INSUFFICIENT-FUNDS)
    (var-set total-grant-fund (- (var-get total-grant-fund) amount))
    (map-set grant-escrows grant-id {
      amount: amount,
      recipient: recipient,
      expires-at: expires-at,
      created-by: tx-sender,
    })
    (map-set grant-applications grant-id
      (merge grant-data { status: STATUS-ESCROWED })
    )
    (ok true)
  )
)

(define-public (claim-escrow (grant-id uint))
  (let (
      (escrow (unwrap! (map-get? grant-escrows grant-id) ERR-GRANT-NOT-FOUND))
      (recipient (get recipient escrow))
      (amount (get amount escrow))
      (grant-data (unwrap! (map-get? grant-applications grant-id) ERR-GRANT-NOT-FOUND))
    )
    (asserts! (is-eq tx-sender recipient) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status grant-data) STATUS-ESCROWED) ERR-INVALID-STATUS)
    (asserts! (<= stacks-block-height (get expires-at escrow)) ERR-INVALID-STATUS)
    (try! (as-contract (stx-transfer? amount tx-sender recipient)))
    (map-set grant-applications grant-id
      (merge grant-data {
        status: STATUS-DISTRIBUTED,
        distributed-at: (some stacks-block-height),
      })
    )
    (map-delete grant-escrows grant-id)
    (map-delete user-applications recipient)
    (ok true)
  )
)

(define-public (cancel-escrow (grant-id uint))
  (let (
      (escrow (unwrap! (map-get? grant-escrows grant-id) ERR-GRANT-NOT-FOUND))
      (grant-data (unwrap! (map-get? grant-applications grant-id) ERR-GRANT-NOT-FOUND))
      (amount (get amount escrow))
    )
    (asserts!
      (or (is-approved-reviewer tx-sender) (is-eq tx-sender (var-get contract-owner)))
      ERR-NOT-AUTHORIZED
    )
    (asserts! (is-eq (get status grant-data) STATUS-ESCROWED) ERR-INVALID-STATUS)
    (asserts! (> stacks-block-height (get expires-at escrow)) ERR-INVALID-STATUS)
    (var-set total-grant-fund (+ (var-get total-grant-fund) amount))
    (map-delete grant-escrows grant-id)
    (map-set grant-applications grant-id
      (merge grant-data { status: STATUS-APPROVED })
    )
    (ok true)
  )
)
