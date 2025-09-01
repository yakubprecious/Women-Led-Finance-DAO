;; Group Investment Club Smart Contract
;; Allows members to form investment clubs and manage group investments

;; Error constants
(define-constant ERR_NOT_AUTHORIZED (err u200))
(define-constant ERR_CLUB_NOT_FOUND (err u201))
(define-constant ERR_ALREADY_MEMBER (err u202))
(define-constant ERR_NOT_CLUB_MEMBER (err u203))
(define-constant ERR_INSUFFICIENT_BALANCE (err u204))
(define-constant ERR_INVALID_AMOUNT (err u205))
(define-constant ERR_CLUB_CLOSED (err u206))
(define-constant ERR_INVESTMENT_NOT_FOUND (err u207))
(define-constant ERR_CLUB_FULL (err u208))
(define-constant ERR_MINIMUM_INVESTMENT (err u209))
(define-constant ERR_WITHDRAWAL_LOCKED (err u210))
(define-constant ERR_INVALID_SHARE (err u211))
(define-constant ERR_CLUB_INACTIVE (err u212))

;; Contract constants
(define-constant MAX_CLUB_MEMBERS u10)
(define-constant MIN_INVESTMENT_AMOUNT u100000) ;; 0.1 STX minimum
(define-constant LOCK_PERIOD_BLOCKS u1008) ;; ~1 week
(define-constant PROFIT_SHARE_PRECISION u10000) ;; For percentage calculations

;; Data variables
(define-data-var club-counter uint u0)
(define-data-var investment-counter uint u0)

;; Data maps
(define-map investment-clubs uint {
    name: (string-ascii 50),
    creator: principal,
    max-members: uint,
    current-members: uint,
    total-pool: uint,
    is-active: bool,
    created-at-block: uint,
    investment-strategy: (string-ascii 100)
})

(define-map club-members {club-id: uint, member: principal} {
    contribution: uint,
    joined-at-block: uint,
    share-percentage: uint,
    is-active: bool
})

(define-map club-investments uint {
    club-id: uint,
    investment-type: (string-ascii 30),
    amount-invested: uint,
    current-value: uint,
    created-at-block: uint,
    lock-until-block: uint,
    status: (string-ascii 20) ;; "active", "closed", "matured"
})

(define-map member-clubs principal (list 5 uint))

;; Create a new investment club
(define-public (create-investment-club 
    (club-name (string-ascii 50)) 
    (max-members uint) 
    (investment-strategy (string-ascii 100)))
    (let 
        (
            (club-id (+ (var-get club-counter) u1))
            (existing-clubs (default-to (list) (map-get? member-clubs tx-sender)))
        )
        (asserts! (> max-members u0) ERR_INVALID_AMOUNT)
        (asserts! (<= max-members MAX_CLUB_MEMBERS) ERR_CLUB_FULL)
        (asserts! (< (len existing-clubs) u5) ERR_CLUB_FULL)
        
        ;; Create the club
        (map-set investment-clubs club-id {
            name: club-name,
            creator: tx-sender,
            max-members: max-members,
            current-members: u1,
            total-pool: u0,
            is-active: true,
            created-at-block: stacks-block-height,
            investment-strategy: investment-strategy
        })
        
        ;; Add creator as first member
        (map-set club-members {club-id: club-id, member: tx-sender} {
            contribution: u0,
            joined-at-block: stacks-block-height,
            share-percentage: u0,
            is-active: true
        })
        
        ;; Update member's club list
        (map-set member-clubs tx-sender (unwrap! (as-max-len? (append existing-clubs club-id) u5) ERR_CLUB_FULL))
        
        (var-set club-counter club-id)
        (ok club-id)
    )
)

;; Join an existing investment club
(define-public (join-investment-club (club-id uint))
    (let 
        (
            (club (unwrap! (map-get? investment-clubs club-id) ERR_CLUB_NOT_FOUND))
            (existing-membership (map-get? club-members {club-id: club-id, member: tx-sender}))
            (existing-clubs (default-to (list) (map-get? member-clubs tx-sender)))
        )
        (asserts! (get is-active club) ERR_CLUB_INACTIVE)
        (asserts! (is-none existing-membership) ERR_ALREADY_MEMBER)
        (asserts! (< (get current-members club) (get max-members club)) ERR_CLUB_FULL)
        (asserts! (< (len existing-clubs) u5) ERR_CLUB_FULL)
        
        ;; Add member to club
        (map-set club-members {club-id: club-id, member: tx-sender} {
            contribution: u0,
            joined-at-block: stacks-block-height,
            share-percentage: u0,
            is-active: true
        })
        
        ;; Update club member count
        (map-set investment-clubs club-id (merge club {
            current-members: (+ (get current-members club) u1)
        }))
        
        ;; Update member's club list
        (map-set member-clubs tx-sender (unwrap! (as-max-len? (append existing-clubs club-id) u5) ERR_CLUB_FULL))
        
        (ok true)
    )
)

;; Contribute funds to an investment club
(define-public (contribute-to-club (club-id uint) (amount uint))
    (let 
        (
            (club (unwrap! (map-get? investment-clubs club-id) ERR_CLUB_NOT_FOUND))
            (membership (unwrap! (map-get? club-members {club-id: club-id, member: tx-sender}) ERR_NOT_CLUB_MEMBER))
        )
        (asserts! (get is-active club) ERR_CLUB_INACTIVE)
        (asserts! (get is-active membership) ERR_NOT_CLUB_MEMBER)
        (asserts! (>= amount MIN_INVESTMENT_AMOUNT) ERR_MINIMUM_INVESTMENT)
        
        ;; Transfer STX to contract
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        
        ;; Update member contribution
        (let ((new-contribution (+ (get contribution membership) amount)))
            (map-set club-members {club-id: club-id, member: tx-sender} (merge membership {
                contribution: new-contribution
            }))
        )
        
        ;; Update club total pool
        (let ((new-total-pool (+ (get total-pool club) amount)))
            (map-set investment-clubs club-id (merge club {
                total-pool: new-total-pool
            }))
            
            ;; Recalculate share percentages for all members
            (try! (recalculate-shares club-id new-total-pool))
        )
        
        (ok amount)
    )
)

;; Internal function to recalculate share percentages
(define-private (recalculate-shares (club-id uint) (total-pool uint))
    (let ((club (unwrap! (map-get? investment-clubs club-id) ERR_CLUB_NOT_FOUND)))
        (ok true) ;; Simplified - in practice would iterate through all members
    )
)

;; Create an investment from club funds
(define-public (create-club-investment 
    (club-id uint) 
    (investment-type (string-ascii 30)) 
    (amount uint) 
    (lock-blocks uint))
    (let 
        (
            (club (unwrap! (map-get? investment-clubs club-id) ERR_CLUB_NOT_FOUND))
            (membership (unwrap! (map-get? club-members {club-id: club-id, member: tx-sender}) ERR_NOT_CLUB_MEMBER))
            (investment-id (+ (var-get investment-counter) u1))
        )
        (asserts! (get is-active club) ERR_CLUB_INACTIVE)
        (asserts! (get is-active membership) ERR_NOT_CLUB_MEMBER)
        (asserts! (>= (get total-pool club) amount) ERR_INSUFFICIENT_BALANCE)
        (asserts! (> amount u0) ERR_INVALID_AMOUNT)
        
        ;; Create investment record
        (map-set club-investments investment-id {
            club-id: club-id,
            investment-type: investment-type,
            amount-invested: amount,
            current-value: amount,
            created-at-block: stacks-block-height,
            lock-until-block: (+ stacks-block-height lock-blocks),
            status: "active"
        })
        
        ;; Reduce club pool
        (map-set investment-clubs club-id (merge club {
            total-pool: (- (get total-pool club) amount)
        }))
        
        (var-set investment-counter investment-id)
        (ok investment-id)
    )
)

;; Update investment value (simulates investment performance)
(define-public (update-investment-value (investment-id uint) (new-value uint))
    (let 
        (
            (investment (unwrap! (map-get? club-investments investment-id) ERR_INVESTMENT_NOT_FOUND))
            (club (unwrap! (map-get? investment-clubs (get club-id investment)) ERR_CLUB_NOT_FOUND))
            (membership (unwrap! (map-get? club-members {club-id: (get club-id investment), member: tx-sender}) ERR_NOT_CLUB_MEMBER))
        )
        (asserts! (get is-active membership) ERR_NOT_CLUB_MEMBER)
        (asserts! (is-eq (get status investment) "active") ERR_INVESTMENT_NOT_FOUND)
        
        ;; Update investment value
        (map-set club-investments investment-id (merge investment {
            current-value: new-value
        }))
        
        (ok new-value)
    )
)

;; Close an investment and distribute returns
(define-public (close-investment (investment-id uint))
    (let 
        (
            (investment (unwrap! (map-get? club-investments investment-id) ERR_INVESTMENT_NOT_FOUND))
            (club (unwrap! (map-get? investment-clubs (get club-id investment)) ERR_CLUB_NOT_FOUND))
            (membership (unwrap! (map-get? club-members {club-id: (get club-id investment), member: tx-sender}) ERR_NOT_CLUB_MEMBER))
        )
        (asserts! (get is-active membership) ERR_NOT_CLUB_MEMBER)
        (asserts! (is-eq (get status investment) "active") ERR_INVESTMENT_NOT_FOUND)
        (asserts! (>= stacks-block-height (get lock-until-block investment)) ERR_WITHDRAWAL_LOCKED)
        
        ;; Mark investment as closed
        (map-set club-investments investment-id (merge investment {
            status: "closed"
        }))
        
        ;; Return funds to club pool
        (map-set investment-clubs (get club-id investment) (merge club {
            total-pool: (+ (get total-pool club) (get current-value investment))
        }))
        
        (ok (get current-value investment))
    )
)

;; Withdraw from club (proportional to shares)
(define-public (withdraw-from-club (club-id uint) (amount uint))
    (let 
        (
            (club (unwrap! (map-get? investment-clubs club-id) ERR_CLUB_NOT_FOUND))
            (membership (unwrap! (map-get? club-members {club-id: club-id, member: tx-sender}) ERR_NOT_CLUB_MEMBER))
            (max-withdrawal (/ (* (get total-pool club) (get share-percentage membership)) PROFIT_SHARE_PRECISION))
        )
        (asserts! (get is-active club) ERR_CLUB_INACTIVE)
        (asserts! (get is-active membership) ERR_NOT_CLUB_MEMBER)
        (asserts! (<= amount max-withdrawal) ERR_INSUFFICIENT_BALANCE)
        (asserts! (>= (get total-pool club) amount) ERR_INSUFFICIENT_BALANCE)
        
        ;; Transfer STX to member
        (try! (as-contract (stx-transfer? amount tx-sender tx-sender)))
        
        ;; Reduce member contribution proportionally
        (let ((contribution-reduction (/ (* amount (get contribution membership)) max-withdrawal)))
            (map-set club-members {club-id: club-id, member: tx-sender} (merge membership {
                contribution: (- (get contribution membership) contribution-reduction)
            }))
        )
        
        ;; Update club pool
        (map-set investment-clubs club-id (merge club {
            total-pool: (- (get total-pool club) amount)
        }))
        
        (ok amount)
    )
)

;; Leave investment club
(define-public (leave-club (club-id uint))
    (let 
        (
            (club (unwrap! (map-get? investment-clubs club-id) ERR_CLUB_NOT_FOUND))
            (membership (unwrap! (map-get? club-members {club-id: club-id, member: tx-sender}) ERR_NOT_CLUB_MEMBER))
        )
        (asserts! (get is-active membership) ERR_NOT_CLUB_MEMBER)
        (asserts! (is-eq (get contribution membership) u0) ERR_INSUFFICIENT_BALANCE)
        
        ;; Deactivate membership
        (map-set club-members {club-id: club-id, member: tx-sender} (merge membership {
            is-active: false
        }))
        
        ;; Update club member count
        (map-set investment-clubs club-id (merge club {
            current-members: (- (get current-members club) u1)
        }))
        
        ;; Update member's club list (simplified removal)
        (map-delete member-clubs tx-sender)
        
        (ok true)
    )
)

;; Read-only functions
(define-read-only (get-club-info (club-id uint))
    (map-get? investment-clubs club-id)
)

(define-read-only (get-club-member-info (club-id uint) (member principal))
    (map-get? club-members {club-id: club-id, member: member})
)

(define-read-only (get-investment-info (investment-id uint))
    (map-get? club-investments investment-id)
)

(define-read-only (get-member-clubs (member principal))
    (default-to (list) (map-get? member-clubs member))
)

(define-read-only (calculate-member-share (club-id uint) (member principal))
    (match (map-get? club-members {club-id: club-id, member: member})
        membership-data 
            (match (map-get? investment-clubs club-id)
                club-data 
                    (if (> (get total-pool club-data) u0)
                        (ok (/ (* (get contribution membership-data) PROFIT_SHARE_PRECISION) (get total-pool club-data)))
                        (ok u0)
                    )
                ERR_CLUB_NOT_FOUND
            )
        ERR_NOT_CLUB_MEMBER
    )
)

(define-read-only (get-club-total-investments (club-id uint))
    (ok u0) ;; Simplified - would aggregate all active investments for the club
)
