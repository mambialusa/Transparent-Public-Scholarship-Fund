(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-amount (err u103))
(define-constant err-insufficient-funds (err u104))
(define-constant err-already-exists (err u105))
(define-constant err-invalid-status (err u106))
(define-constant err-application-closed (err u107))
(define-constant err-voting-closed (err u108))
(define-constant err-already-voted (err u109))
(define-constant err-insufficient-voting-power (err u110))
(define-constant err-voting-period-active (err u111))
(define-constant err-not-recurring (err u112))
(define-constant err-disbursement-not-ready (err u113))
(define-constant err-all-disbursed (err u114))

(define-data-var next-scholarship-id uint u1)
(define-data-var next-application-id uint u1)
(define-data-var total-fund-balance uint u0)
(define-data-var voting-duration uint u144)
(define-data-var minimum-voting-power uint u1000000)
(define-data-var next-recurring-id uint u1)

(define-map scholarships
    uint
    {
        title: (string-ascii 100),
        description: (string-ascii 500),
        amount: uint,
        deadline: uint,
        max-recipients: uint,
        current-recipients: uint,
        creator: principal,
        active: bool,
    }
)

(define-map applications
    uint
    {
        scholarship-id: uint,
        applicant: principal,
        essay: (string-ascii 1000),
        gpa: uint,
        financial-need: uint,
        status: (string-ascii 20),
        applied-at: uint,
        reviewed-at: (optional uint),
    }
)

(define-map scholarship-applications
    {
        scholarship-id: uint,
        applicant: principal,
    }
    uint
)

(define-map user-applications
    principal
    (list 50 uint)
)

(define-map scholarship-recipients
    {
        scholarship-id: uint,
        recipient: principal,
    }
    {
        amount-awarded: uint,
        awarded-at: uint,
    }
)

(define-map reviewers
    principal
    bool
)

(define-map donor-contributions
    principal
    uint
)

(define-map application-votes
    uint
    {
        votes-for: uint,
        votes-against: uint,
        voting-ends: uint,
        voting-started: bool,
    }
)

(define-map user-votes
    {
        application-id: uint,
        voter: principal,
    }
    {
        vote-weight: uint,
        vote-direction: bool,
        voted-at: uint,
    }
)

(define-map recurring-scholarships
    uint
    {
        recipient: principal,
        total-amount: uint,
        amount-per-period: uint,
        period-length: uint,
        total-periods: uint,
        periods-disbursed: uint,
        start-block: uint,
        last-disbursed-block: uint,
        scholarship-id: uint,
        active: bool,
    }
)

(define-map recipient-recurring-ids
    principal
    (list 20 uint)
)

(define-public (initialize)
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (map-set reviewers contract-owner true)
        (ok true)
    )
)

(define-public (add-reviewer (reviewer principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (map-set reviewers reviewer true)
        (ok true)
    )
)

(define-public (remove-reviewer (reviewer principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (not (is-eq reviewer contract-owner)) err-unauthorized)
        (map-delete reviewers reviewer)
        (ok true)
    )
)

(define-public (donate-to-fund (amount uint))
    (begin
        (asserts! (> amount u0) err-invalid-amount)
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        (let ((current-contribution (default-to u0 (map-get? donor-contributions tx-sender))))
            (map-set donor-contributions tx-sender
                (+ current-contribution amount)
            )
        )
        (var-set total-fund-balance (+ (var-get total-fund-balance) amount))
        (ok amount)
    )
)

(define-public (create-scholarship
        (title (string-ascii 100))
        (description (string-ascii 500))
        (amount uint)
        (deadline uint)
        (max-recipients uint)
    )
    (let (
            (scholarship-id (var-get next-scholarship-id))
            (current-block burn-block-height)
        )
        (asserts! (> amount u0) err-invalid-amount)
        (asserts! (> deadline current-block) err-invalid-amount)
        (asserts! (> max-recipients u0) err-invalid-amount)
        (asserts! (>= (var-get total-fund-balance) amount) err-insufficient-funds)

        (map-set scholarships scholarship-id {
            title: title,
            description: description,
            amount: amount,
            deadline: deadline,
            max-recipients: max-recipients,
            current-recipients: u0,
            creator: tx-sender,
            active: true,
        })

        (var-set next-scholarship-id (+ scholarship-id u1))
        (ok scholarship-id)
    )
)

(define-public (apply-for-scholarship
        (scholarship-id uint)
        (essay (string-ascii 1000))
        (gpa uint)
        (financial-need uint)
    )
    (let (
            (application-id (var-get next-application-id))
            (scholarship (unwrap! (map-get? scholarships scholarship-id) err-not-found))
            (current-block burn-block-height)
        )
        (asserts! (get active scholarship) err-application-closed)
        (asserts! (< current-block (get deadline scholarship))
            err-application-closed
        )
        (asserts!
            (is-none (map-get? scholarship-applications {
                scholarship-id: scholarship-id,
                applicant: tx-sender,
            }))
            err-already-exists
        )
        (asserts! (and (>= gpa u0) (<= gpa u400)) err-invalid-amount)
        (asserts! (and (>= financial-need u1) (<= financial-need u10))
            err-invalid-amount
        )

        (map-set applications application-id {
            scholarship-id: scholarship-id,
            applicant: tx-sender,
            essay: essay,
            gpa: gpa,
            financial-need: financial-need,
            status: "pending",
            applied-at: current-block,
            reviewed-at: none,
        })

        (map-set scholarship-applications {
            scholarship-id: scholarship-id,
            applicant: tx-sender,
        }
            application-id
        )

        (let ((current-apps (default-to (list) (map-get? user-applications tx-sender))))
            (map-set user-applications tx-sender
                (unwrap! (as-max-len? (append current-apps application-id) u50)
                    err-invalid-amount
                ))
        )

        (var-set next-application-id (+ application-id u1))
        (ok application-id)
    )
)

(define-public (review-application
        (application-id uint)
        (approve bool)
    )
    (let (
            (application (unwrap! (map-get? applications application-id) err-not-found))
            (scholarship-id (get scholarship-id application))
            (scholarship (unwrap! (map-get? scholarships scholarship-id) err-not-found))
            (current-block burn-block-height)
        )
        (asserts! (default-to false (map-get? reviewers tx-sender))
            err-unauthorized
        )
        (asserts! (is-eq (get status application) "pending") err-invalid-status)

        (if approve
            (begin
                (asserts!
                    (< (get current-recipients scholarship)
                        (get max-recipients scholarship)
                    )
                    err-invalid-amount
                )

                (map-set applications application-id
                    (merge application {
                        status: "approved",
                        reviewed-at: (some current-block),
                    })
                )

                (map-set scholarships scholarship-id
                    (merge scholarship { current-recipients: (+ (get current-recipients scholarship) u1) })
                )

                (map-set scholarship-recipients {
                    scholarship-id: scholarship-id,
                    recipient: (get applicant application),
                } {
                    amount-awarded: (get amount scholarship),
                    awarded-at: current-block,
                })

                (try! (as-contract (stx-transfer? (get amount scholarship) tx-sender
                    (get applicant application)
                )))
                (var-set total-fund-balance
                    (- (var-get total-fund-balance) (get amount scholarship))
                )

                (ok true)
            )
            (begin
                (map-set applications application-id
                    (merge application {
                        status: "rejected",
                        reviewed-at: (some current-block),
                    })
                )
                (ok false)
            )
        )
    )
)

(define-public (close-scholarship (scholarship-id uint))
    (let ((scholarship (unwrap! (map-get? scholarships scholarship-id) err-not-found)))
        (asserts! (is-eq tx-sender (get creator scholarship)) err-unauthorized)
        (map-set scholarships scholarship-id
            (merge scholarship { active: false })
        )
        (ok true)
    )
)

(define-public (start-voting (application-id uint))
    (let (
            (application (unwrap! (map-get? applications application-id) err-not-found))
            (current-block burn-block-height)
            (voting-end (+ current-block (var-get voting-duration)))
        )
        (asserts! (default-to false (map-get? reviewers tx-sender))
            err-unauthorized
        )
        (asserts! (is-eq (get status application) "pending") err-invalid-status)
        (asserts! (is-none (map-get? application-votes application-id))
            err-already-exists
        )

        (map-set application-votes application-id {
            votes-for: u0,
            votes-against: u0,
            voting-ends: voting-end,
            voting-started: true,
        })

        (ok voting-end)
    )
)

(define-public (vote-on-application
        (application-id uint)
        (vote-for bool)
    )
    (let (
            (application (unwrap! (map-get? applications application-id) err-not-found))
            (voting-info (unwrap! (map-get? application-votes application-id) err-not-found))
            (current-block burn-block-height)
            (voter-contribution (default-to u0 (map-get? donor-contributions tx-sender)))
            (vote-weight (/ voter-contribution u1000000))
        )
        (asserts! (get voting-started voting-info) err-voting-closed)
        (asserts! (< current-block (get voting-ends voting-info))
            err-voting-closed
        )
        (asserts! (>= voter-contribution (var-get minimum-voting-power))
            err-insufficient-voting-power
        )
        (asserts!
            (is-none (map-get? user-votes {
                application-id: application-id,
                voter: tx-sender,
            }))
            err-already-voted
        )

        (map-set user-votes {
            application-id: application-id,
            voter: tx-sender,
        } {
            vote-weight: vote-weight,
            vote-direction: vote-for,
            voted-at: current-block,
        })

        (if vote-for
            (map-set application-votes application-id
                (merge voting-info { votes-for: (+ (get votes-for voting-info) vote-weight) })
            )
            (map-set application-votes application-id
                (merge voting-info { votes-against: (+ (get votes-against voting-info) vote-weight) })
            )
        )

        (ok vote-weight)
    )
)

(define-public (finalize-vote (application-id uint))
    (let (
            (application (unwrap! (map-get? applications application-id) err-not-found))
            (voting-info (unwrap! (map-get? application-votes application-id) err-not-found))
            (current-block burn-block-height)
            (scholarship-id (get scholarship-id application))
            (scholarship (unwrap! (map-get? scholarships scholarship-id) err-not-found))
            (votes-for (get votes-for voting-info))
            (votes-against (get votes-against voting-info))
        )
        (asserts! (default-to false (map-get? reviewers tx-sender))
            err-unauthorized
        )
        (asserts! (>= current-block (get voting-ends voting-info))
            err-voting-period-active
        )
        (asserts! (is-eq (get status application) "pending") err-invalid-status)

        (if (> votes-for votes-against)
            (begin
                (asserts!
                    (< (get current-recipients scholarship)
                        (get max-recipients scholarship)
                    )
                    err-invalid-amount
                )

                (map-set applications application-id
                    (merge application {
                        status: "approved",
                        reviewed-at: (some current-block),
                    })
                )

                (map-set scholarships scholarship-id
                    (merge scholarship { current-recipients: (+ (get current-recipients scholarship) u1) })
                )

                (map-set scholarship-recipients {
                    scholarship-id: scholarship-id,
                    recipient: (get applicant application),
                } {
                    amount-awarded: (get amount scholarship),
                    awarded-at: current-block,
                })

                (try! (as-contract (stx-transfer? (get amount scholarship) tx-sender
                    (get applicant application)
                )))
                (var-set total-fund-balance
                    (- (var-get total-fund-balance) (get amount scholarship))
                )

                (ok true)
            )
            (begin
                (map-set applications application-id
                    (merge application {
                        status: "rejected",
                        reviewed-at: (some current-block),
                    })
                )
                (ok false)
            )
        )
    )
)

(define-read-only (get-scholarship (scholarship-id uint))
    (map-get? scholarships scholarship-id)
)

(define-read-only (get-application (application-id uint))
    (map-get? applications application-id)
)

(define-read-only (get-fund-balance)
    (var-get total-fund-balance)
)

(define-read-only (get-user-applications (user principal))
    (map-get? user-applications user)
)

(define-read-only (is-reviewer (user principal))
    (default-to false (map-get? reviewers user))
)

(define-read-only (get-scholarship-recipient
        (scholarship-id uint)
        (recipient principal)
    )
    (map-get? scholarship-recipients {
        scholarship-id: scholarship-id,
        recipient: recipient,
    })
)

(define-read-only (get-user-application-for-scholarship
        (scholarship-id uint)
        (applicant principal)
    )
    (map-get? scholarship-applications {
        scholarship-id: scholarship-id,
        applicant: applicant,
    })
)

(define-read-only (get-next-scholarship-id)
    (var-get next-scholarship-id)
)

(define-read-only (get-next-application-id)
    (var-get next-application-id)
)

(define-read-only (get-voting-power (user principal))
    (let ((contribution (default-to u0 (map-get? donor-contributions user))))
        (/ contribution u1000000)
    )
)

(define-read-only (is-eligible-voter (user principal))
    (let ((contribution (default-to u0 (map-get? donor-contributions user))))
        (>= contribution (var-get minimum-voting-power))
    )
)

(define-read-only (get-vote-results (application-id uint))
    (map-get? application-votes application-id)
)

(define-read-only (get-user-vote
        (application-id uint)
        (user principal)
    )
    (map-get? user-votes {
        application-id: application-id,
        voter: user,
    })
)

(define-read-only (get-donor-contribution (user principal))
    (default-to u0 (map-get? donor-contributions user))
)

(define-read-only (get-voting-settings)
    {
        voting-duration: (var-get voting-duration),
        minimum-voting-power: (var-get minimum-voting-power),
    }
)

(define-public (create-recurring-scholarship
        (recipient principal)
        (scholarship-id uint)
        (total-amount uint)
        (period-length uint)
        (total-periods uint)
    )
    (let (
            (recurring-id (var-get next-recurring-id))
            (scholarship (unwrap! (map-get? scholarships scholarship-id) err-not-found))
            (current-block burn-block-height)
            (amount-per-period (/ total-amount total-periods))
        )
        (asserts! (default-to false (map-get? reviewers tx-sender))
            err-unauthorized
        )
        (asserts! (> total-amount u0) err-invalid-amount)
        (asserts! (> period-length u0) err-invalid-amount)
        (asserts! (> total-periods u0) err-invalid-amount)
        (asserts! (>= (var-get total-fund-balance) total-amount)
            err-insufficient-funds
        )

        (map-set recurring-scholarships recurring-id {
            recipient: recipient,
            total-amount: total-amount,
            amount-per-period: amount-per-period,
            period-length: period-length,
            total-periods: total-periods,
            periods-disbursed: u0,
            start-block: current-block,
            last-disbursed-block: current-block,
            scholarship-id: scholarship-id,
            active: true,
        })

        (let ((current-ids (default-to (list) (map-get? recipient-recurring-ids recipient))))
            (map-set recipient-recurring-ids recipient
                (unwrap! (as-max-len? (append current-ids recurring-id) u20)
                    err-invalid-amount
                ))
        )

        (var-set next-recurring-id (+ recurring-id u1))
        (ok recurring-id)
    )
)

(define-public (disburse-next-payment (recurring-id uint))
    (let (
            (recurring (unwrap! (map-get? recurring-scholarships recurring-id) err-not-found))
            (current-block burn-block-height)
            (blocks-since-last (- current-block (get last-disbursed-block recurring)))
        )
        (asserts! (get active recurring) err-not-recurring)
        (asserts!
            (< (get periods-disbursed recurring) (get total-periods recurring))
            err-all-disbursed
        )
        (asserts! (>= blocks-since-last (get period-length recurring))
            err-disbursement-not-ready
        )
        (asserts!
            (>= (var-get total-fund-balance) (get amount-per-period recurring))
            err-insufficient-funds
        )

        (try! (as-contract (stx-transfer? (get amount-per-period recurring) tx-sender
            (get recipient recurring)
        )))

        (let ((new-periods-disbursed (+ (get periods-disbursed recurring) u1)))
            (map-set recurring-scholarships recurring-id
                (merge recurring {
                    periods-disbursed: new-periods-disbursed,
                    last-disbursed-block: current-block,
                    active: (< new-periods-disbursed (get total-periods recurring)),
                })
            )
        )

        (var-set total-fund-balance
            (- (var-get total-fund-balance) (get amount-per-period recurring))
        )

        (ok (get amount-per-period recurring))
    )
)

(define-public (cancel-recurring-scholarship (recurring-id uint))
    (let ((recurring (unwrap! (map-get? recurring-scholarships recurring-id) err-not-found)))
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (map-set recurring-scholarships recurring-id
            (merge recurring { active: false })
        )
        (ok true)
    )
)

(define-read-only (get-recurring-scholarship (recurring-id uint))
    (map-get? recurring-scholarships recurring-id)
)

(define-read-only (get-recipient-recurring-scholarships (recipient principal))
    (map-get? recipient-recurring-ids recipient)
)

(define-read-only (is-disbursement-ready (recurring-id uint))
    (match (map-get? recurring-scholarships recurring-id)
        recurring-data (let (
                (current-block burn-block-height)
                (blocks-since-last (- current-block (get last-disbursed-block recurring-data)))
            )
            (and
                (get active recurring-data)
                (< (get periods-disbursed recurring-data)
                    (get total-periods recurring-data)
                )
                (>= blocks-since-last (get period-length recurring-data))
            )
        )
        false
    )
)
