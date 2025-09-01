(define-constant ERR_NOT_AUTHORIZED (err u100))
(define-constant ERR_INSUFFICIENT_BALANCE (err u101))
(define-constant ERR_ALREADY_MEMBER (err u102))
(define-constant ERR_NOT_MEMBER (err u103))
(define-constant ERR_INVALID_AMOUNT (err u104))
(define-constant ERR_LOAN_EXISTS (err u105))
(define-constant ERR_NO_LOAN (err u106))
(define-constant ERR_LOAN_NOT_DUE (err u107))
(define-constant ERR_PROPOSAL_NOT_FOUND (err u108))
(define-constant ERR_ALREADY_VOTED (err u109))
(define-constant ERR_VOTING_ENDED (err u110))
(define-constant ERR_MIN_MEMBERS_NOT_MET (err u111))

(define-constant CONTRACT_OWNER tx-sender)
(define-constant MIN_MEMBERS u5)
(define-constant LOAN_DURATION_BLOCKS u144)
(define-constant INTEREST_RATE u10)
(define-constant VOTING_DURATION_BLOCKS u1008)

(define-data-var total-pool uint u0)
(define-data-var member-count uint u0)
(define-data-var proposal-counter uint u0)
(define-data-var emergency-fund uint u0)

(define-map members principal {
    is-verified: bool,
    contribution: uint,
    reputation-score: uint,
    joined-at-block: uint
})

(define-map loans principal {
    amount: uint,
    interest: uint,
    due-block: uint,
    is-active: bool
})

(define-map proposals uint {
    proposer: principal,
    proposal-type: (string-ascii 20),
    amount: uint,
    recipient: principal,
    description: (string-ascii 200),
    yes-votes: uint,
    no-votes: uint,
    voting-end-block: uint,
    executed: bool
})

(define-map votes {proposal-id: uint, voter: principal} bool)

(define-map savings-goals principal {
    target-amount: uint,
    current-amount: uint,
    deadline-block: uint,
    completed: bool
})

(define-public (register-member (woman-principal principal))
    (let ((current-member (map-get? members woman-principal)))
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
        (asserts! (is-none current-member) ERR_ALREADY_MEMBER)
        (map-set members woman-principal {
            is-verified: true,
            contribution: u0,
            reputation-score: u100,
            joined-at-block: stacks-block-height
        })
        (var-set member-count (+ (var-get member-count) u1))
        (ok true)
    )
)

(define-public (contribute (amount uint))
    (let ((member (unwrap! (map-get? members tx-sender) ERR_NOT_MEMBER)))
        (asserts! (> amount u0) ERR_INVALID_AMOUNT)
        (asserts! (get is-verified member) ERR_NOT_AUTHORIZED)
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        (map-set members tx-sender (merge member {
            contribution: (+ (get contribution member) amount)
        }))
        (var-set total-pool (+ (var-get total-pool) amount))
        (var-set emergency-fund (+ (var-get emergency-fund) (/ amount u10)))
        (ok amount)
    )
)

(define-public (request-loan (amount uint))
    (let (
        (member (unwrap! (map-get? members tx-sender) ERR_NOT_MEMBER))
        (existing-loan (map-get? loans tx-sender))
        (interest (/ (* amount INTEREST_RATE) u100))
        (total-owed (+ amount interest))
    )
        (asserts! (get is-verified member) ERR_NOT_AUTHORIZED)
        (asserts! (is-none existing-loan) ERR_LOAN_EXISTS)
        (asserts! (> amount u0) ERR_INVALID_AMOUNT)
        (asserts! (<= total-owed (var-get total-pool)) ERR_INSUFFICIENT_BALANCE)
        (asserts! (>= (get contribution member) (/ amount u2)) ERR_NOT_AUTHORIZED)
        (map-set loans tx-sender {
            amount: amount,
            interest: interest,
            due-block: (+ stacks-block-height LOAN_DURATION_BLOCKS),
            is-active: true
        })
        (try! (as-contract (stx-transfer? amount tx-sender tx-sender)))
        (var-set total-pool (- (var-get total-pool) amount))
        (ok amount)
    )
)

(define-public (repay-loan)
    (let (
        (loan (unwrap! (map-get? loans tx-sender) ERR_NO_LOAN))
        (member (unwrap! (map-get? members tx-sender) ERR_NOT_MEMBER))
        (total-owed (+ (get amount loan) (get interest loan)))
    )
        (asserts! (get is-active loan) ERR_NO_LOAN)
        (try! (stx-transfer? total-owed tx-sender (as-contract tx-sender)))
        (map-delete loans tx-sender)
        (var-set total-pool (+ (var-get total-pool) total-owed))
        (map-set members tx-sender (merge member {
            reputation-score: (+ (get reputation-score member) u10)
        }))
        (ok total-owed)
    )
)

(define-public (create-proposal (proposal-type (string-ascii 20)) (amount uint) (recipient principal) (description (string-ascii 200)))
    (let (
        (member (unwrap! (map-get? members tx-sender) ERR_NOT_MEMBER))
        (proposal-id (+ (var-get proposal-counter) u1))
    )
        (asserts! (get is-verified member) ERR_NOT_AUTHORIZED)
        (asserts! (>= (var-get member-count) MIN_MEMBERS) ERR_MIN_MEMBERS_NOT_MET)
        (asserts! (> amount u0) ERR_INVALID_AMOUNT)
        (map-set proposals proposal-id {
            proposer: tx-sender,
            proposal-type: proposal-type,
            amount: amount,
            recipient: recipient,
            description: description,
            yes-votes: u0,
            no-votes: u0,
            voting-end-block: (+ stacks-block-height VOTING_DURATION_BLOCKS),
            executed: false
        })
        (var-set proposal-counter proposal-id)
        (ok proposal-id)
    )
)

(define-public (vote-proposal (proposal-id uint) (vote-yes bool))
    (let (
        (proposal (unwrap! (map-get? proposals proposal-id) ERR_PROPOSAL_NOT_FOUND))
        (member (unwrap! (map-get? members tx-sender) ERR_NOT_MEMBER))
        (vote-key {proposal-id: proposal-id, voter: tx-sender})
    )
        (asserts! (get is-verified member) ERR_NOT_AUTHORIZED)
        (asserts! (is-none (map-get? votes vote-key)) ERR_ALREADY_VOTED)
        (asserts! (<= stacks-block-height (get voting-end-block proposal)) ERR_VOTING_ENDED)
        (map-set votes vote-key true)
        (if vote-yes
            (map-set proposals proposal-id (merge proposal {
                yes-votes: (+ (get yes-votes proposal) u1)
            }))
            (map-set proposals proposal-id (merge proposal {
                no-votes: (+ (get no-votes proposal) u1)
            }))
        )
        (ok vote-yes)
    )
)

(define-public (execute-proposal (proposal-id uint))
    (let (
        (proposal (unwrap! (map-get? proposals proposal-id) ERR_PROPOSAL_NOT_FOUND))
        (total-votes (+ (get yes-votes proposal) (get no-votes proposal)))
        (majority-threshold (/ (var-get member-count) u2))
    )
        (asserts! (> stacks-block-height (get voting-end-block proposal)) ERR_VOTING_ENDED)
        (asserts! (not (get executed proposal)) ERR_NOT_AUTHORIZED)
        (asserts! (>= total-votes majority-threshold) ERR_MIN_MEMBERS_NOT_MET)
        (asserts! (> (get yes-votes proposal) (get no-votes proposal)) ERR_NOT_AUTHORIZED)
        (if (is-eq (get proposal-type proposal) "loan")
            (begin
                (try! (as-contract (stx-transfer? (get amount proposal) tx-sender (get recipient proposal))))
                (var-set total-pool (- (var-get total-pool) (get amount proposal)))
            )
            (begin
                (try! (as-contract (stx-transfer? (get amount proposal) tx-sender (get recipient proposal))))
                (var-set emergency-fund (- (var-get emergency-fund) (get amount proposal)))
            )
        )
        (map-set proposals proposal-id (merge proposal {executed: true}))
        (ok true)
    )
)

(define-public (set-savings-goal (target-amount uint) (deadline-blocks uint))
    (let ((member (unwrap! (map-get? members tx-sender) ERR_NOT_MEMBER)))
        (asserts! (get is-verified member) ERR_NOT_AUTHORIZED)
        (asserts! (> target-amount u0) ERR_INVALID_AMOUNT)
        (map-set savings-goals tx-sender {
            target-amount: target-amount,
            current-amount: u0,
            deadline-block: (+ stacks-block-height deadline-blocks),
            completed: false
        })
        (ok target-amount)
    )
)

(define-public (contribute-to-goal (amount uint))
    (let (
        (goal (unwrap! (map-get? savings-goals tx-sender) ERR_NOT_MEMBER))
        (member (unwrap! (map-get? members tx-sender) ERR_NOT_MEMBER))
    )
        (asserts! (get is-verified member) ERR_NOT_AUTHORIZED)
        (asserts! (> amount u0) ERR_INVALID_AMOUNT)
        (asserts! (not (get completed goal)) ERR_NOT_AUTHORIZED)
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        (let ((new-amount (+ (get current-amount goal) amount)))
            (map-set savings-goals tx-sender (merge goal {
                current-amount: new-amount,
                completed: (>= new-amount (get target-amount goal))
            }))
        )
        (ok amount)
    )
)

(define-public (emergency-withdrawal (amount uint))
    (let ((member (unwrap! (map-get? members tx-sender) ERR_NOT_MEMBER)))
        (asserts! (get is-verified member) ERR_NOT_AUTHORIZED)
        (asserts! (> amount u0) ERR_INVALID_AMOUNT)
        (asserts! (<= amount (var-get emergency-fund)) ERR_INSUFFICIENT_BALANCE)
        (asserts! (>= (get reputation-score member) u150) ERR_NOT_AUTHORIZED)
        (try! (as-contract (stx-transfer? amount tx-sender tx-sender)))
        (var-set emergency-fund (- (var-get emergency-fund) amount))
        (map-set members tx-sender (merge member {
            reputation-score: (- (get reputation-score member) u20)
        }))
        (ok amount)
    )
)

(define-read-only (get-member-info (member-principal principal))
    (map-get? members member-principal)
)

(define-read-only (get-loan-info (borrower principal))
    (map-get? loans borrower)
)

(define-read-only (get-proposal-info (proposal-id uint))
    (map-get? proposals proposal-id)
)

(define-read-only (get-pool-stats)
    {
        total-pool: (var-get total-pool),   
        member-count: (var-get member-count),
        emergency-fund: (var-get emergency-fund)
    }
)

(define-read-only (get-savings-goal (member-principal principal))
    (map-get? savings-goals member-principal)
)

(define-read-only (calculate-loan-eligibility (member-principal principal))
    (match (map-get? members member-principal)
        member-data (ok (/ (get contribution member-data) u2))
        ERR_NOT_MEMBER
    )
)

(define-read-only (is-loan-overdue (borrower principal))
    (match (map-get? loans borrower)
        loan-data (ok (and (get is-active loan-data) (> stacks-block-height (get due-block loan-data))))
        ERR_NO_LOAN
    )
)
