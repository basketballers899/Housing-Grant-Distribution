(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_NOT_FOUND (err u101))
(define-constant ERR_ALREADY_EXISTS (err u102))
(define-constant ERR_INVALID_AMOUNT (err u103))
(define-constant ERR_INSUFFICIENT_FUNDS (err u104))
(define-constant ERR_INVALID_STATUS (err u105))
(define-constant ERR_APPLICATION_CLOSED (err u106))
(define-constant ERR_ALREADY_APPLIED (err u107))
(define-constant ERR_INVALID_SCORE (err u108))
(define-constant ERR_ALREADY_SCORED (err u109))

(define-data-var contract-admin principal CONTRACT_OWNER)
(define-data-var total-grants-distributed uint u0)
(define-data-var total-applications uint u0)
(define-data-var application-deadline uint u0)
(define-data-var max-grant-amount uint u50000000000)
(define-data-var min-grant-amount uint u1000000000)

(define-map grant-programs
    uint
    {
        name: (string-ascii 50),
        description: (string-ascii 200),
        total-budget: uint,
        allocated-budget: uint,
        max-grant-per-applicant: uint,
        is-active: bool,
        created-at: uint,
    }
)

(define-map grant-applications
    uint
    {
        applicant: principal,
        program-id: uint,
        requested-amount: uint,
        status: (string-ascii 20),
        application-data: (string-ascii 500),
        submitted-at: uint,
        reviewed-at: (optional uint),
        reviewer: (optional principal),
    }
)

(define-map applicant-grants
    {
        applicant: principal,
        program-id: uint,
    }
    {
        application-id: uint,
        amount-received: uint,
        status: (string-ascii 20),
    }
)

(define-map program-stats
    uint
    {
        total-applications: uint,
        approved-applications: uint,
        rejected-applications: uint,
        total-distributed: uint,
    }
)

(define-map application-scores
    uint
    {
        financial-need: uint,
        project-impact: uint,
        feasibility: uint,
        total-score: uint,
        scored-at: uint,
        scorer: principal,
    }
)

(define-map scoring-weights
    uint
    {
        financial-weight: uint,
        impact-weight: uint,
        feasibility-weight: uint,
        max-score-per-category: uint,
    }
)

(define-data-var next-program-id uint u1)
(define-data-var next-application-id uint u1)

(define-read-only (get-contract-admin)
    (var-get contract-admin)
)

(define-read-only (get-program-info (program-id uint))
    (map-get? grant-programs program-id)
)

(define-read-only (get-application-info (application-id uint))
    (map-get? grant-applications application-id)
)

(define-read-only (get-applicant-grant-info
        (applicant principal)
        (program-id uint)
    )
    (map-get? applicant-grants {
        applicant: applicant,
        program-id: program-id,
    })
)

(define-read-only (get-program-stats (program-id uint))
    (map-get? program-stats program-id)
)

(define-read-only (get-application-score (application-id uint))
    (map-get? application-scores application-id)
)

(define-read-only (get-scoring-weights (program-id uint))
    (map-get? scoring-weights program-id)
)

(define-read-only (get-contract-stats)
    {
        total-grants-distributed: (var-get total-grants-distributed),
        total-applications: (var-get total-applications),
        application-deadline: (var-get application-deadline),
        max-grant-amount: (var-get max-grant-amount),
        min-grant-amount: (var-get min-grant-amount),
    }
)

(define-read-only (is-application-open)
    (< stacks-block-height (var-get application-deadline))
)

(define-private (is-admin (caller principal))
    (is-eq caller (var-get contract-admin))
)

(define-public (set-admin (new-admin principal))
    (begin
        (asserts! (is-admin tx-sender) ERR_UNAUTHORIZED)
        (var-set contract-admin new-admin)
        (ok true)
    )
)

(define-public (set-application-deadline (deadline uint))
    (begin
        (asserts! (is-admin tx-sender) ERR_UNAUTHORIZED)
        (var-set application-deadline deadline)
        (ok true)
    )
)

(define-public (set-grant-limits
        (max-amount uint)
        (min-amount uint)
    )
    (begin
        (asserts! (is-admin tx-sender) ERR_UNAUTHORIZED)
        (asserts! (> max-amount min-amount) ERR_INVALID_AMOUNT)
        (var-set max-grant-amount max-amount)
        (var-set min-grant-amount min-amount)
        (ok true)
    )
)

(define-public (create-grant-program
        (name (string-ascii 50))
        (description (string-ascii 200))
        (total-budget uint)
        (max-grant-per-applicant uint)
    )
    (let ((program-id (var-get next-program-id)))
        (asserts! (is-admin tx-sender) ERR_UNAUTHORIZED)
        (asserts! (> total-budget u0) ERR_INVALID_AMOUNT)
        (asserts! (> max-grant-per-applicant u0) ERR_INVALID_AMOUNT)
        (asserts! (<= max-grant-per-applicant (var-get max-grant-amount))
            ERR_INVALID_AMOUNT
        )

        (map-set grant-programs program-id {
            name: name,
            description: description,
            total-budget: total-budget,
            allocated-budget: u0,
            max-grant-per-applicant: max-grant-per-applicant,
            is-active: true,
            created-at: stacks-block-height,
        })

        (map-set program-stats program-id {
            total-applications: u0,
            approved-applications: u0,
            rejected-applications: u0,
            total-distributed: u0,
        })

        (map-set scoring-weights program-id {
            financial-weight: u40,
            impact-weight: u35,
            feasibility-weight: u25,
            max-score-per-category: u100,
        })

        (var-set next-program-id (+ program-id u1))
        (ok program-id)
    )
)

(define-public (toggle-program-status (program-id uint))
    (let ((program (unwrap! (map-get? grant-programs program-id) ERR_NOT_FOUND)))
        (asserts! (is-admin tx-sender) ERR_UNAUTHORIZED)

        (map-set grant-programs program-id
            (merge program { is-active: (not (get is-active program)) })
        )
        (ok true)
    )
)

(define-public (submit-application
        (program-id uint)
        (requested-amount uint)
        (application-data (string-ascii 500))
    )
    (let (
            (program (unwrap! (map-get? grant-programs program-id) ERR_NOT_FOUND))
            (application-id (var-get next-application-id))
            (existing-grant (map-get? applicant-grants {
                applicant: tx-sender,
                program-id: program-id,
            }))
        )
        (asserts! (is-application-open) ERR_APPLICATION_CLOSED)
        (asserts! (get is-active program) ERR_INVALID_STATUS)
        (asserts! (is-none existing-grant) ERR_ALREADY_APPLIED)
        (asserts! (>= requested-amount (var-get min-grant-amount))
            ERR_INVALID_AMOUNT
        )
        (asserts! (<= requested-amount (get max-grant-per-applicant program))
            ERR_INVALID_AMOUNT
        )

        (map-set grant-applications application-id {
            applicant: tx-sender,
            program-id: program-id,
            requested-amount: requested-amount,
            status: "pending",
            application-data: application-data,
            submitted-at: stacks-block-height,
            reviewed-at: none,
            reviewer: none,
        })

        (map-set applicant-grants {
            applicant: tx-sender,
            program-id: program-id,
        } {
            application-id: application-id,
            amount-received: u0,
            status: "pending",
        })

        (let ((current-stats (unwrap! (map-get? program-stats program-id) ERR_NOT_FOUND)))
            (map-set program-stats program-id
                (merge current-stats { total-applications: (+ (get total-applications current-stats) u1) })
            )
        )

        (var-set next-application-id (+ application-id u1))
        (var-set total-applications (+ (var-get total-applications) u1))
        (ok application-id)
    )
)

(define-public (review-application
        (application-id uint)
        (decision (string-ascii 20))
        (grant-amount uint)
    )
    (let (
            (application (unwrap! (map-get? grant-applications application-id) ERR_NOT_FOUND))
            (program (unwrap! (map-get? grant-programs (get program-id application))
                ERR_NOT_FOUND
            ))
            (current-stats (unwrap! (map-get? program-stats (get program-id application))
                ERR_NOT_FOUND
            ))
        )
        (asserts! (is-admin tx-sender) ERR_UNAUTHORIZED)
        (asserts! (is-eq (get status application) "pending") ERR_INVALID_STATUS)

        (if (is-eq decision "approved")
            (begin
                (asserts! (> grant-amount u0) ERR_INVALID_AMOUNT)
                (asserts! (<= grant-amount (get requested-amount application))
                    ERR_INVALID_AMOUNT
                )
                (asserts!
                    (<= (+ (get allocated-budget program) grant-amount)
                        (get total-budget program)
                    )
                    ERR_INSUFFICIENT_FUNDS
                )

                (map-set grant-programs (get program-id application)
                    (merge program { allocated-budget: (+ (get allocated-budget program) grant-amount) })
                )

                (map-set applicant-grants {
                    applicant: (get applicant application),
                    program-id: (get program-id application),
                } {
                    application-id: application-id,
                    amount-received: grant-amount,
                    status: "approved",
                })

                (map-set program-stats (get program-id application)
                    (merge current-stats {
                        approved-applications: (+ (get approved-applications current-stats) u1),
                        total-distributed: (+ (get total-distributed current-stats) grant-amount),
                    })
                )

                (var-set total-grants-distributed
                    (+ (var-get total-grants-distributed) grant-amount)
                )
            )
            (begin
                (map-set applicant-grants {
                    applicant: (get applicant application),
                    program-id: (get program-id application),
                } {
                    application-id: application-id,
                    amount-received: u0,
                    status: "rejected",
                })

                (map-set program-stats (get program-id application)
                    (merge current-stats { rejected-applications: (+ (get rejected-applications current-stats) u1) })
                )
            )
        )

        (map-set grant-applications application-id
            (merge application {
                status: decision,
                reviewed-at: (some stacks-block-height),
                reviewer: (some tx-sender),
            })
        )

        (ok true)
    )
)

(define-public (withdraw-grant (program-id uint))
    (let ((grant-info (unwrap!
            (map-get? applicant-grants {
                applicant: tx-sender,
                program-id: program-id,
            })
            ERR_NOT_FOUND
        )))
        (asserts! (is-eq (get status grant-info) "approved") ERR_INVALID_STATUS)
        (asserts! (> (get amount-received grant-info) u0) ERR_INVALID_AMOUNT)

        (try! (stx-transfer? (get amount-received grant-info) (as-contract tx-sender)
            tx-sender
        ))

        (map-set applicant-grants {
            applicant: tx-sender,
            program-id: program-id,
        }
            (merge grant-info { status: "distributed" })
        )

        (ok (get amount-received grant-info))
    )
)

(define-public (fund-contract (amount uint))
    (begin
        (asserts! (is-admin tx-sender) ERR_UNAUTHORIZED)
        (asserts! (> amount u0) ERR_INVALID_AMOUNT)

        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        (ok true)
    )
)

(define-public (emergency-withdraw
        (amount uint)
        (recipient principal)
    )
    (begin
        (asserts! (is-admin tx-sender) ERR_UNAUTHORIZED)
        (asserts! (> amount u0) ERR_INVALID_AMOUNT)

        (try! (stx-transfer? amount (as-contract tx-sender) recipient))
        (ok true)
    )
)

(define-public (set-scoring-weights
        (program-id uint)
        (financial-weight uint)
        (impact-weight uint)
        (feasibility-weight uint)
        (max-score uint)
    )
    (let ((program (unwrap! (map-get? grant-programs program-id) ERR_NOT_FOUND)))
        (asserts! (is-admin tx-sender) ERR_UNAUTHORIZED)
        (asserts!
            (is-eq (+ financial-weight (+ impact-weight feasibility-weight)) u100)
            ERR_INVALID_SCORE
        )
        (asserts! (> max-score u0) ERR_INVALID_SCORE)

        (map-set scoring-weights program-id {
            financial-weight: financial-weight,
            impact-weight: impact-weight,
            feasibility-weight: feasibility-weight,
            max-score-per-category: max-score,
        })
        (ok true)
    )
)

(define-public (score-application
        (application-id uint)
        (financial-need uint)
        (project-impact uint)
        (feasibility uint)
    )
    (let (
            (application (unwrap! (map-get? grant-applications application-id) ERR_NOT_FOUND))
            (weights (unwrap! (map-get? scoring-weights (get program-id application))
                ERR_NOT_FOUND
            ))
            (existing-score (map-get? application-scores application-id))
            (max-score (get max-score-per-category weights))
        )
        (asserts! (is-admin tx-sender) ERR_UNAUTHORIZED)
        (asserts! (is-none existing-score) ERR_ALREADY_SCORED)
        (asserts! (is-eq (get status application) "pending") ERR_INVALID_STATUS)
        (asserts! (<= financial-need max-score) ERR_INVALID_SCORE)
        (asserts! (<= project-impact max-score) ERR_INVALID_SCORE)
        (asserts! (<= feasibility max-score) ERR_INVALID_SCORE)

        (let (
                (weighted-financial (* financial-need (get financial-weight weights)))
                (weighted-impact (* project-impact (get impact-weight weights)))
                (weighted-feasibility (* feasibility (get feasibility-weight weights)))
                (total-score (/
                    (+ weighted-financial
                        (+ weighted-impact weighted-feasibility)
                    )
                    u100
                ))
            )
            (map-set application-scores application-id {
                financial-need: financial-need,
                project-impact: project-impact,
                feasibility: feasibility,
                total-score: total-score,
                scored-at: stacks-block-height,
                scorer: tx-sender,
            })
            (ok total-score)
        )
    )
)

(define-read-only (get-ranked-applications
        (program-id uint)
        (limit uint)
    )
    (let ((applications-list (list)))
        applications-list
    )
)

(define-private (application-has-higher-score
        (app1-id uint)
        (app2-id uint)
    )
    (let (
            (score1 (map-get? application-scores app1-id))
            (score2 (map-get? application-scores app2-id))
        )
        (match score1
            s1 (match score2
                s2 (> (get total-score s1) (get total-score s2))
                false
            )
            false
        )
    )
)
