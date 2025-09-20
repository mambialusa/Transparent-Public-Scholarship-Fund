(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-amount (err u103))
(define-constant err-insufficient-funds (err u104))
(define-constant err-already-exists (err u105))
(define-constant err-invalid-status (err u106))
(define-constant err-application-closed (err u107))

(define-data-var next-scholarship-id uint u1)
(define-data-var next-application-id uint u1)
(define-data-var total-fund-balance uint u0)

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
