;; Trade Credit Exchange Platform Smart Contract
;; Enables verified businesses to create, exchange, and settle trade credits in a decentralized network
;; Features include credit limits, expiration management, bilateral relationship tracking, and credit transferability

;; Authorization and access control errors
(define-constant ERR-UNAUTHORIZED-ACCESS (err u1001))
(define-constant ERR-BUSINESS-NOT-VERIFIED (err u1007))
(define-constant ERR-SELF-CREDIT-PROHIBITED (err u1009))

;; Amount and value validation errors
(define-constant ERR-INVALID-AMOUNT (err u1002))
(define-constant ERR-INSUFFICIENT-BALANCE (err u1004))
(define-constant ERR-CREDIT-LIMIT-EXCEEDED (err u1010))

;; Credit state and lifecycle errors
(define-constant ERR-CREDIT-NOT-FOUND (err u1003))
(define-constant ERR-CREDIT-EXPIRED (err u1005))
(define-constant ERR-CREDIT-ALREADY-REDEEMED (err u1006))
(define-constant ERR-INVALID-EXPIRY (err u1008))
(define-constant ERR-INVALID-CREDIT-ID (err u1013))

;; Input validation errors
(define-constant ERR-INVALID-PRINCIPAL (err u1011))
(define-constant ERR-INVALID-STRING (err u1012))

;; Platform administrator with elevated privileges
(define-constant platform-administrator tx-sender)

;; Maximum allowable credit value per transaction (10,000 STX in micro-STX units)
(define-constant maximum-single-credit-amount u10000000000)

;; Standard credit validity period measured in Bitcoin blocks (180 days)
(define-constant standard-credit-validity-blocks u25920)

;; Sequential identifier for newly created credits
(define-data-var credit-id-counter uint u1)

;; Platform-wide metrics for total credit activity
(define-data-var total-credits-created uint u0)
(define-data-var total-credits-settled uint u0)

;; Registry mapping business principals to their verification status and profile information
(define-map verified-business-profiles
    principal 
    {
        verification-status: bool,
        verification-block-height: uint,
        business-name: (string-ascii 100),
        trust-score: uint
    }
)

;; Complete record of all issued credits with lifecycle metadata
(define-map active-credit-records
    uint 
    {
        issuing-business: principal,
        receiving-business: principal,
        credit-amount: uint,
        issued-at-block: uint,
        valid-until-block: uint,
        settlement-status: bool,
        settled-at-block: (optional uint),
        credit-memo: (string-ascii 500)
    }
)

;; Tracks total outstanding (unredeemed) credits issued by each business
(define-map business-liability-ledger principal uint)

;; Maximum concurrent credit exposure allowed per business
(define-map credit-issuance-limits principal uint)

;; Historical trading relationship data between business pairs
(define-map trading-relationship-metrics
    {issuer: principal, receiver: principal}
    {
        total-credits-value: uint,
        total-settled-value: uint,
        last-activity-block: uint,
        partnership-reliability-score: uint
    }
)

;; Retrieves complete verification profile for a given business address
(define-read-only (fetch-business-profile (business-principal principal))
    (map-get? verified-business-profiles business-principal)
)

;; Returns full details of a specific credit by its identifier
(define-read-only (fetch-credit-information (credit-id uint))
    (map-get? active-credit-records credit-id)
)

;; Gets current outstanding credit liability for a business
(define-read-only (fetch-business-outstanding-credits (business-principal principal))
    (default-to u0 (map-get? business-liability-ledger business-principal))
)

;; Retrieves maximum credit issuance capacity for a business
(define-read-only (fetch-credit-limit (business-principal principal))
    (default-to u0 (map-get? credit-issuance-limits business-principal))
)

;; Fetches trading history metrics between two specific businesses
(define-read-only (fetch-trading-partnership-data (issuer-principal principal) (receiver-principal principal))
    (map-get? trading-relationship-metrics {issuer: issuer-principal, receiver: receiver-principal})
)

;; Returns aggregate platform statistics including total activity
(define-read-only (fetch-platform-analytics)
    {
        credits-issued-count: (var-get total-credits-created),
        credits-settled-count: (var-get total-credits-settled),
        next-available-id: (var-get credit-id-counter)
    }
)

;; Validates whether a credit is active, unredeemed, and not expired
(define-read-only (is-credit-valid-for-settlement (credit-id uint))
    (match (map-get? active-credit-records credit-id)
        credit-data 
            (and 
                (not (get settlement-status credit-data))
                (>= (get valid-until-block credit-data) block-height)
            )
        false
    )
)

;; Internal validation: confirms business has active verification
(define-private (is-business-verified (business-principal principal))
    (match (map-get? verified-business-profiles business-principal)
        profile-data (get verification-status profile-data)
        false
    )
)

;; Internal validation: ensures business name meets minimum requirements
(define-private (is-valid-business-name (name-input (string-ascii 100)))
    (> (len name-input) u0)
)

;; Internal validation: confirms memo field is within acceptable bounds
(define-private (is-valid-memo-content (memo-input (string-ascii 500)))
    (>= (len memo-input) u0)
)

;; Internal check: verifies credit record exists in the ledger
(define-private (does-credit-exist (credit-id uint))
    (is-some (map-get? active-credit-records credit-id))
)

;; Internal validation: ensures principal is a valid business address
(define-private (is-valid-business-address (address-principal principal))
    (and 
        (not (is-eq address-principal (as-contract tx-sender)))
        (not (is-eq address-principal 'SP000000000000000000002Q6VF78))
    )
)

;; Updates relationship metrics after credit issuance or settlement activity
(define-private (record-trading-activity 
    (issuer-principal principal) 
    (receiver-principal principal) 
    (activity-amount uint) 
    (is-settlement-activity bool))
    (let
        (
            (current-relationship 
                (default-to 
                    {
                        total-credits-value: u0, 
                        total-settled-value: u0, 
                        last-activity-block: u0, 
                        partnership-reliability-score: u50
                    }
                    (map-get? trading-relationship-metrics {issuer: issuer-principal, receiver: receiver-principal})
                )
            )
        )
        (map-set trading-relationship-metrics 
            {issuer: issuer-principal, receiver: receiver-principal}
            {
                total-credits-value: (if is-settlement-activity 
                    (get total-credits-value current-relationship)
                    (+ (get total-credits-value current-relationship) activity-amount)
                ),
                total-settled-value: (if is-settlement-activity
                    (+ (get total-settled-value current-relationship) activity-amount)
                    (get total-settled-value current-relationship)
                ),
                last-activity-block: block-height,
                partnership-reliability-score: (let ((incremented-score (+ (get partnership-reliability-score current-relationship) u1))) 
                    (if (<= incremented-score u100) incremented-score u100))
            }
        )
    )
)

;; Administrator function to register and verify a new business on the platform
(define-public (onboard-verified-business 
    (business-principal principal) 
    (company-name (string-ascii 100)) 
    (initial-credit-limit uint))
    (begin
        (asserts! (is-eq tx-sender platform-administrator) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (is-valid-business-address business-principal) ERR-INVALID-PRINCIPAL)
        (asserts! (is-valid-business-name company-name) ERR-INVALID-STRING)
        (asserts! (<= initial-credit-limit maximum-single-credit-amount) ERR-INVALID-AMOUNT)
        (asserts! (> initial-credit-limit u0) ERR-INVALID-AMOUNT)
        
        (map-set verified-business-profiles business-principal
            {
                verification-status: true,
                verification-block-height: block-height,
                business-name: company-name,
                trust-score: u50
            }
        )
        (map-set credit-issuance-limits business-principal initial-credit-limit)
        (ok true)
    )
)

;; Administrator function to modify credit capacity for verified businesses
(define-public (update-credit-capacity (business-principal principal) (new-limit-amount uint))
    (begin
        (asserts! (is-eq tx-sender platform-administrator) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (is-business-verified business-principal) ERR-BUSINESS-NOT-VERIFIED)
        (asserts! (<= new-limit-amount maximum-single-credit-amount) ERR-INVALID-AMOUNT)
        (asserts! (> new-limit-amount u0) ERR-INVALID-AMOUNT)
        
        (map-set credit-issuance-limits business-principal new-limit-amount)
        (ok true)
    )
)

;; Issues a new trade credit from the calling business to a recipient business
(define-public (issue-business-credit 
    (recipient-principal principal) 
    (credit-value uint) 
    (validity-period-blocks uint) 
    (transaction-memo (string-ascii 500)))
    (let
        (
            (new-credit-identifier (var-get credit-id-counter))
            (issuer-maximum-capacity (fetch-credit-limit tx-sender))
            (issuer-current-liability (fetch-business-outstanding-credits tx-sender))
            (expiration-block-height (+ block-height (if (is-eq validity-period-blocks u0) standard-credit-validity-blocks validity-period-blocks)))
        )
        
        ;; Comprehensive precondition validation
        (asserts! (is-business-verified tx-sender) ERR-BUSINESS-NOT-VERIFIED)
        (asserts! (is-business-verified recipient-principal) ERR-BUSINESS-NOT-VERIFIED)
        (asserts! (not (is-eq tx-sender recipient-principal)) ERR-SELF-CREDIT-PROHIBITED)
        (asserts! (> credit-value u0) ERR-INVALID-AMOUNT)
        (asserts! (<= credit-value maximum-single-credit-amount) ERR-INVALID-AMOUNT)
        (asserts! (<= (+ issuer-current-liability credit-value) issuer-maximum-capacity) ERR-CREDIT-LIMIT-EXCEEDED)
        (asserts! (> validity-period-blocks u0) ERR-INVALID-EXPIRY)
        (asserts! (is-valid-memo-content transaction-memo) ERR-INVALID-STRING)
        
        ;; Create permanent credit record
        (map-set active-credit-records new-credit-identifier
            {
                issuing-business: tx-sender,
                receiving-business: recipient-principal,
                credit-amount: credit-value,
                issued-at-block: block-height,
                valid-until-block: expiration-block-height,
                settlement-status: false,
                settled-at-block: none,
                credit-memo: transaction-memo
            }
        )
        
        ;; Update issuer's outstanding liability
        (map-set business-liability-ledger tx-sender (+ issuer-current-liability credit-value))
        
        ;; Record trading relationship activity
        (record-trading-activity tx-sender recipient-principal credit-value false)
        
        ;; Increment global tracking counters
        (var-set credit-id-counter (+ new-credit-identifier u1))
        (var-set total-credits-created (+ (var-get total-credits-created) u1))
        
        (ok new-credit-identifier)
    )
)

;; Allows credit recipient to redeem a valid outstanding credit
(define-public (redeem-received-credit (credit-id uint))
    (begin
        (asserts! (does-credit-exist credit-id) ERR-CREDIT-NOT-FOUND)
        (match (map-get? active-credit-records credit-id)
            credit-data
                (let
                    (
                        (issuer-principal (get issuing-business credit-data))
                        (recipient-principal (get receiving-business credit-data))
                        (redemption-value (get credit-amount credit-data))
                        (issuer-liability-balance (fetch-business-outstanding-credits issuer-principal))
                    )
                    
                    ;; Validate redemption authorization and conditions
                    (asserts! (is-eq tx-sender recipient-principal) ERR-UNAUTHORIZED-ACCESS)
                    (asserts! (not (get settlement-status credit-data)) ERR-CREDIT-ALREADY-REDEEMED)
                    (asserts! (>= (get valid-until-block credit-data) block-height) ERR-CREDIT-EXPIRED)
                    (asserts! (>= issuer-liability-balance redemption-value) ERR-INSUFFICIENT-BALANCE)
                    
                    ;; Update credit record to settled state
                    (map-set active-credit-records credit-id
                        (merge credit-data {settlement-status: true, settled-at-block: (some block-height)})
                    )
                    
                    ;; Reduce issuer's outstanding liability
                    (map-set business-liability-ledger issuer-principal (- issuer-liability-balance redemption-value))
                    
                    ;; Update bilateral trading metrics
                    (record-trading-activity issuer-principal recipient-principal redemption-value true)
                    
                    ;; Track settlement in platform statistics
                    (var-set total-credits-settled (+ (var-get total-credits-settled) u1))
                    
                    (ok true)
                )
            ERR-CREDIT-NOT-FOUND
        )
    )
)

;; Enables transfer of credit ownership to another verified business
(define-public (transfer-credit-to-business 
    (credit-id uint) 
    (new-recipient-principal principal) 
    (transfer-amount uint))
    (begin
        (asserts! (does-credit-exist credit-id) ERR-CREDIT-NOT-FOUND)
        (match (map-get? active-credit-records credit-id)
            credit-data
                (let
                    (
                        (full-credit-value (get credit-amount credit-data))
                        (remaining-credit-value (- full-credit-value transfer-amount))
                    )
                    
                    ;; Validate transfer preconditions
                    (asserts! (is-eq tx-sender (get receiving-business credit-data)) ERR-UNAUTHORIZED-ACCESS)
                    (asserts! (is-business-verified new-recipient-principal) ERR-BUSINESS-NOT-VERIFIED)
                    (asserts! (not (is-eq tx-sender new-recipient-principal)) ERR-SELF-CREDIT-PROHIBITED)
                    (asserts! (not (get settlement-status credit-data)) ERR-CREDIT-ALREADY-REDEEMED)
                    (asserts! (>= (get valid-until-block credit-data) block-height) ERR-CREDIT-EXPIRED)
                    (asserts! (> transfer-amount u0) ERR-INVALID-AMOUNT)
                    (asserts! (<= transfer-amount full-credit-value) ERR-INVALID-AMOUNT)
                    
                    ;; Handle full credit transfer by reassigning recipient
                    (if (is-eq transfer-amount full-credit-value)
                        (begin
                            (map-set active-credit-records credit-id
                                (merge credit-data {receiving-business: new-recipient-principal})
                            )
                            (ok credit-id)
                        )
                        ;; Handle partial transfer by splitting credit
                        (let
                            (
                                (split-credit-identifier (var-get credit-id-counter))
                                (blocks-until-expiry (- (get valid-until-block credit-data) block-height))
                            )
                            
                            ;; Reduce original credit to remaining value
                            (map-set active-credit-records credit-id
                                (merge credit-data {credit-amount: remaining-credit-value})
                            )
                            
                            ;; Create new credit record for transferred portion
                            (map-set active-credit-records split-credit-identifier
                                {
                                    issuing-business: (get issuing-business credit-data),
                                    receiving-business: new-recipient-principal,
                                    credit-amount: transfer-amount,
                                    issued-at-block: block-height,
                                    valid-until-block: (get valid-until-block credit-data),
                                    settlement-status: false,
                                    settled-at-block: none,
                                    credit-memo: "Transferred credit"
                                }
                            )
                            
                            ;; Advance credit identifier counter
                            (var-set credit-id-counter (+ split-credit-identifier u1))
                            
                            (ok split-credit-identifier)
                        )
                    )
                )
            ERR-CREDIT-NOT-FOUND
        )
    )
)

;; Allows issuer to cancel an outstanding unredeemed credit
(define-public (cancel-outstanding-credit (credit-id uint))
    (begin
        (asserts! (does-credit-exist credit-id) ERR-CREDIT-NOT-FOUND)
        (match (map-get? active-credit-records credit-id)
            credit-data
                (let
                    (
                        (issuer-principal (get issuing-business credit-data))
                        (cancelled-credit-amount (get credit-amount credit-data))
                        (issuer-liability-balance (fetch-business-outstanding-credits issuer-principal))
                    )
                    
                    ;; Validate cancellation authorization
                    (asserts! (is-eq tx-sender issuer-principal) ERR-UNAUTHORIZED-ACCESS)
                    (asserts! (not (get settlement-status credit-data)) ERR-CREDIT-ALREADY-REDEEMED)
                    
                    ;; Mark credit as settled (effectively cancelled)
                    (map-set active-credit-records credit-id
                        (merge credit-data {settlement-status: true, settled-at-block: (some block-height)})
                    )
                    
                    ;; Return cancelled amount to issuer's available capacity
                    (map-set business-liability-ledger issuer-principal (- issuer-liability-balance cancelled-credit-amount))
                    
                    (ok true)
                )
            ERR-CREDIT-NOT-FOUND
        )
    )
)