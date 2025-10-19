;; title: PatentLicensing
;; version: 1.0.0
;; summary: A multi-signature wallet for patent licensing deals
;; description: This contract manages patent licensing agreements requiring approval from both inventor and licensee

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-DEAL-NOT-FOUND (err u101))
(define-constant ERR-DEAL-ALREADY-EXISTS (err u102))
(define-constant ERR-ALREADY-APPROVED (err u103))
(define-constant ERR-NOT-READY-TO-EXECUTE (err u104))
(define-constant ERR-ALREADY-EXECUTED (err u105))
(define-constant ERR-TRANSFER-FAILED (err u106))
(define-constant ERR-DEAL-CANCELLED (err u107))
(define-constant ERR-INSUFFICIENT-BALANCE (err u108))

;; Data variables
(define-data-var deal-nonce uint u0)

;; Data maps
(define-map patent-deals
    uint
    {
        patent-id: (string-ascii 64),
        inventor: principal,
        licensee: principal,
        license-fee: uint,
        inventor-approved: bool,
        licensee-approved: bool,
        executed: bool,
        cancelled: bool,
        created-at: uint
    }
)

(define-map deal-funds
    uint
    uint
)

;; Read-only functions

;; Get deal details by deal ID
(define-read-only (get-deal (deal-id uint))
    (map-get? patent-deals deal-id)
)

;; Get deal funds by deal ID
(define-read-only (get-deal-funds (deal-id uint))
    (default-to u0 (map-get? deal-funds deal-id))
)

;; Get current deal nonce
(define-read-only (get-deal-nonce)
    (var-get deal-nonce)
)

;; Check if a deal is ready to execute (both parties approved, not executed, not cancelled)
(define-read-only (is-deal-ready (deal-id uint))
    (match (map-get? patent-deals deal-id)
        deal (and
                (get inventor-approved deal)
                (get licensee-approved deal)
                (not (get executed deal))
                (not (get cancelled deal))
             )
        false
    )
)

;; Public functions

;; Create a new patent licensing deal
(define-public (create-deal (patent-id (string-ascii 64)) (licensee principal) (license-fee uint))
    (let
        (
            (new-deal-id (var-get deal-nonce))
            (inventor tx-sender)
        )
        ;; Ensure licensee is different from inventor
        (asserts! (not (is-eq inventor licensee)) ERR-NOT-AUTHORIZED)

        ;; Create the deal
        (map-set patent-deals new-deal-id {
            patent-id: patent-id,
            inventor: inventor,
            licensee: licensee,
            license-fee: license-fee,
            inventor-approved: false,
            licensee-approved: false,
            executed: false,
            cancelled: false,
            created-at: block-height
        })

        ;; Initialize funds to zero
        (map-set deal-funds new-deal-id u0)

        ;; Increment nonce
        (var-set deal-nonce (+ new-deal-id u1))

        (ok new-deal-id)
    )
)

;; Inventor approves the deal
(define-public (inventor-approve (deal-id uint))
    (let
        (
            (deal (unwrap! (map-get? patent-deals deal-id) ERR-DEAL-NOT-FOUND))
        )
        ;; Check authorization
        (asserts! (is-eq tx-sender (get inventor deal)) ERR-NOT-AUTHORIZED)

        ;; Check deal is not cancelled or executed
        (asserts! (not (get cancelled deal)) ERR-DEAL-CANCELLED)
        (asserts! (not (get executed deal)) ERR-ALREADY-EXECUTED)

        ;; Check not already approved
        (asserts! (not (get inventor-approved deal)) ERR-ALREADY-APPROVED)

        ;; Update approval
        (map-set patent-deals deal-id (merge deal { inventor-approved: true }))

        (ok true)
    )
)

;; Licensee approves the deal and deposits funds
(define-public (licensee-approve (deal-id uint))
    (let
        (
            (deal (unwrap! (map-get? patent-deals deal-id) ERR-DEAL-NOT-FOUND))
            (license-fee (get license-fee deal))
        )
        ;; Check authorization
        (asserts! (is-eq tx-sender (get licensee deal)) ERR-NOT-AUTHORIZED)

        ;; Check deal is not cancelled or executed
        (asserts! (not (get cancelled deal)) ERR-DEAL-CANCELLED)
        (asserts! (not (get executed deal)) ERR-ALREADY-EXECUTED)

        ;; Check not already approved
        (asserts! (not (get licensee-approved deal)) ERR-ALREADY-APPROVED)

        ;; Transfer funds from licensee to contract
        (unwrap! (stx-transfer? license-fee tx-sender (as-contract tx-sender)) ERR-TRANSFER-FAILED)

        ;; Update deal funds
        (map-set deal-funds deal-id license-fee)

        ;; Update approval
        (map-set patent-deals deal-id (merge deal { licensee-approved: true }))

        (ok true)
    )
)

;; Execute the deal (transfer funds to inventor) - can be called by either party
(define-public (execute-deal (deal-id uint))
    (let
        (
            (deal (unwrap! (map-get? patent-deals deal-id) ERR-DEAL-NOT-FOUND))
            (funds (unwrap! (map-get? deal-funds deal-id) ERR-INSUFFICIENT-BALANCE))
            (inventor (get inventor deal))
        )
        ;; Check authorization (either inventor or licensee can execute)
        (asserts! (or (is-eq tx-sender (get inventor deal)) (is-eq tx-sender (get licensee deal))) ERR-NOT-AUTHORIZED)

        ;; Check both parties have approved
        (asserts! (get inventor-approved deal) ERR-NOT-READY-TO-EXECUTE)
        (asserts! (get licensee-approved deal) ERR-NOT-READY-TO-EXECUTE)

        ;; Check deal is not cancelled or already executed
        (asserts! (not (get cancelled deal)) ERR-DEAL-CANCELLED)
        (asserts! (not (get executed deal)) ERR-ALREADY-EXECUTED)

        ;; Transfer funds from contract to inventor
        (unwrap! (as-contract (stx-transfer? funds tx-sender inventor)) ERR-TRANSFER-FAILED)

        ;; Mark deal as executed
        (map-set patent-deals deal-id (merge deal { executed: true }))

        ;; Clear funds
        (map-set deal-funds deal-id u0)

        (ok true)
    )
)

;; Cancel a deal before execution (only if not both parties have approved)
(define-public (cancel-deal (deal-id uint))
    (let
        (
            (deal (unwrap! (map-get? patent-deals deal-id) ERR-DEAL-NOT-FOUND))
            (funds (get-deal-funds deal-id))
        )
        ;; Check authorization (either party can cancel)
        (asserts! (or (is-eq tx-sender (get inventor deal)) (is-eq tx-sender (get licensee deal))) ERR-NOT-AUTHORIZED)

        ;; Check deal is not already executed or cancelled
        (asserts! (not (get executed deal)) ERR-ALREADY-EXECUTED)
        (asserts! (not (get cancelled deal)) ERR-DEAL-CANCELLED)

        ;; Cannot cancel if both parties have approved
        (asserts! (not (and (get inventor-approved deal) (get licensee-approved deal))) ERR-NOT-READY-TO-EXECUTE)

        ;; Refund any deposited funds to licensee
        (if (> funds u0)
            (unwrap! (as-contract (stx-transfer? funds tx-sender (get licensee deal))) ERR-TRANSFER-FAILED)
            true
        )

        ;; Mark deal as cancelled
        (map-set patent-deals deal-id (merge deal { cancelled: true }))

        ;; Clear funds
        (map-set deal-funds deal-id u0)

        (ok true)
    )
)
