;; GuildDAO - DAO-Based Gaming Guild Smart Contract
;; A decentralized autonomous organization for gaming guilds and eSports teams

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-member (err u101))
(define-constant err-already-member (err u102))
(define-constant err-insufficient-balance (err u103))
(define-constant err-proposal-not-found (err u104))
(define-constant err-proposal-expired (err u105))
(define-constant err-already-voted (err u106))
(define-constant err-insufficient-reputation (err u107))
(define-constant err-invalid-tier (err u108))
(define-constant err-proposal-not-passed (err u109))
(define-constant err-invalid-amount (err u110))
(define-constant err-cooldown-active (err u111))
(define-constant err-quorum-not-met (err u112))

;; Membership tier constants
(define-constant tier-recruit u1)
(define-constant tier-veteran u2)
(define-constant tier-elite u3)
(define-constant tier-legend u4)

;; Guild parameters
(define-constant min-stake u1000000) ;; 1 STX minimum stake
(define-constant voting-period u10080) ;; ~7 days in blocks
(define-constant min-reputation-for-proposals u100)
(define-constant quorum-percentage u30) ;; 30% quorum requirement
(define-constant proposal-cooldown u144) ;; ~1 day cooldown between proposals

;; Data Variables
(define-data-var next-proposal-id uint u1)
(define-data-var treasury-balance uint u0)
(define-data-var total-members uint u0)
(define-data-var guild-name (string-ascii 50) "GuildDAO")

;; Member data structure
(define-map members
  principal
  {
    stake: uint,
    reputation: uint,
    tier: uint,
    join-height: uint,
    last-activity: uint,
    total-votes: uint,
    proposals-created: uint
  }
)

;; Proposal data structure
(define-map proposals
  uint
  {
    creator: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    amount: uint,
    votes-for: uint,
    votes-against: uint,
    start-height: uint,
    end-height: uint,
    executed: bool,
    proposal-type: (string-ascii 20)
  }
)

;; Vote tracking
(define-map proposal-votes
  { proposal-id: uint, voter: principal }
  { support: bool, voting-power: uint }
)

;; Member voting history
(define-map member-last-proposal
  principal
  uint
)

;; Treasury transaction log
(define-map treasury-transactions
  uint
  {
    tx-type: (string-ascii 20),
    amount: uint,
    member: principal,
    height: uint,
    proposal-id: (optional uint)
  }
)

(define-data-var next-tx-id uint u1)

;; Public Functions

;; Join the guild with required stake
(define-public (join-guild (stake uint))
  (let
    (
      (sender tx-sender)
      (current-member (map-get? members sender))
    )
    (asserts! (is-none current-member) err-already-member)
    (asserts! (>= stake min-stake) err-invalid-amount)
    
    ;; Transfer stake to contract
    (try! (stx-transfer? stake sender (as-contract tx-sender)))
    
    ;; Add member to guild
    (map-set members sender
      {
        stake: stake,
        reputation: u50, ;; Starting reputation
        tier: tier-recruit,
        join-height: stacks-block-height,
        last-activity: stacks-block-height,
        total-votes: u0,
        proposals-created: u0
      }
    )
    
    ;; Update guild stats
    (var-set total-members (+ (var-get total-members) u1))
    (var-set treasury-balance (+ (var-get treasury-balance) stake))
    
    ;; Log treasury transaction
    (map-set treasury-transactions (var-get next-tx-id)
      {
        tx-type: "join-stake",
        amount: stake,
        member: sender,
        height: stacks-block-height,
        proposal-id: none
      }
    )
    (var-set next-tx-id (+ (var-get next-tx-id) u1))
    
    (ok true)
  )
)

;; Leave the guild and claim remaining stake
(define-public (leave-guild)
  (let
    (
      (sender tx-sender)
      (member-data (unwrap! (map-get? members sender) err-not-member))
      (refund-amount (get stake member-data))
    )
    ;; Remove member from guild
    (map-delete members sender)
    
    ;; Update guild stats
    (var-set total-members (- (var-get total-members) u1))
    (var-set treasury-balance (- (var-get treasury-balance) refund-amount))
    
    ;; Transfer stake back to member
    (try! (as-contract (stx-transfer? refund-amount tx-sender sender)))
    
    ;; Log treasury transaction
    (map-set treasury-transactions (var-get next-tx-id)
      {
        tx-type: "leave-refund",
        amount: refund-amount,
        member: sender,
        height: stacks-block-height,
        proposal-id: none
      }
    )
    (var-set next-tx-id (+ (var-get next-tx-id) u1))
    
    (ok refund-amount)
  )
)

;; Create a new proposal
(define-public (create-proposal (title (string-ascii 100)) (description (string-ascii 500)) (amount uint) (proposal-type (string-ascii 20)))
  (let
    (
      (sender tx-sender)
      (member-data (unwrap! (map-get? members sender) err-not-member))
      (proposal-id (var-get next-proposal-id))
      (last-proposal-height (default-to u0 (map-get? member-last-proposal sender)))
    )
    ;; Check reputation requirement
    (asserts! (>= (get reputation member-data) min-reputation-for-proposals) err-insufficient-reputation)
    
    ;; Check cooldown period
    (asserts! (>= stacks-block-height (+ last-proposal-height proposal-cooldown)) err-cooldown-active)
    
    ;; Create proposal
    (map-set proposals proposal-id
      {
        creator: sender,
        title: title,
        description: description,
        amount: amount,
        votes-for: u0,
        votes-against: u0,
        start-height: stacks-block-height,
        end-height: (+ stacks-block-height voting-period),
        executed: false,
        proposal-type: proposal-type
      }
    )
    
    ;; Update member stats
    (map-set members sender
      (merge member-data
        {
          proposals-created: (+ (get proposals-created member-data) u1),
          last-activity: stacks-block-height,
          reputation: (+ (get reputation member-data) u10)
        }
      )
    )
    
    ;; Update last proposal tracking
    (map-set member-last-proposal sender stacks-block-height)
    
    ;; Increment proposal counter
    (var-set next-proposal-id (+ proposal-id u1))
    
    (ok proposal-id)
  )
)

;; Vote on a proposal
(define-public (vote-on-proposal (proposal-id uint) (support bool))
  (let
    (
      (sender tx-sender)
      (member-data (unwrap! (map-get? members sender) err-not-member))
      (proposal-data (unwrap! (map-get? proposals proposal-id) err-proposal-not-found))
      (existing-vote (map-get? proposal-votes { proposal-id: proposal-id, voter: sender }))
      (voting-power (calculate-voting-power member-data))
    )
    ;; Check if proposal is still active
    (asserts! (< stacks-block-height (get end-height proposal-data)) err-proposal-expired)
    
    ;; Check if already voted
    (asserts! (is-none existing-vote) err-already-voted)
    
    ;; Record vote
    (map-set proposal-votes
      { proposal-id: proposal-id, voter: sender }
      { support: support, voting-power: voting-power }
    )
    
    ;; Update proposal vote counts
    (if support
      (map-set proposals proposal-id
        (merge proposal-data
          { votes-for: (+ (get votes-for proposal-data) voting-power) }
        )
      )
      (map-set proposals proposal-id
        (merge proposal-data
          { votes-against: (+ (get votes-against proposal-data) voting-power) }
        )
      )
    )
    
    ;; Update member stats
    (map-set members sender
      (merge member-data
        {
          total-votes: (+ (get total-votes member-data) u1),
          last-activity: stacks-block-height,
          reputation: (+ (get reputation member-data) u5)
        }
      )
    )
    
    (ok true)
  )
)

;; Execute a passed proposal
(define-public (execute-proposal (proposal-id uint))
  (let
    (
      (proposal-data (unwrap! (map-get? proposals proposal-id) err-proposal-not-found))
      (total-votes (+ (get votes-for proposal-data) (get votes-against proposal-data)))
      (required-votes (/ (* (var-get total-members) quorum-percentage) u100))
    )
    ;; Check if proposal has ended
    (asserts! (>= stacks-block-height (get end-height proposal-data)) err-proposal-expired)
    
    ;; Check if not already executed
    (asserts! (not (get executed proposal-data)) err-proposal-not-passed)
    
    ;; Check quorum
    (asserts! (>= total-votes required-votes) err-quorum-not-met)
    
    ;; Check if proposal passed
    (asserts! (> (get votes-for proposal-data) (get votes-against proposal-data)) err-proposal-not-passed)
    
    ;; Mark as executed
    (map-set proposals proposal-id
      (merge proposal-data { executed: true })
    )
    
    ;; Execute proposal based on type
    (if (is-eq (get proposal-type proposal-data) "treasury")
      (execute-treasury-proposal proposal-data proposal-id)
      (ok true)
    )
  )
)

;; Helper function to execute treasury proposals
(define-private (execute-treasury-proposal (proposal-data { creator: principal, title: (string-ascii 100), description: (string-ascii 500), amount: uint, votes-for: uint, votes-against: uint, start-height: uint, end-height: uint, executed: bool, proposal-type: (string-ascii 20) }) (proposal-id uint))
  (let
    (
      (amount (get amount proposal-data))
      (recipient (get creator proposal-data))
    )
    ;; Check if treasury has sufficient funds
    (asserts! (>= (var-get treasury-balance) amount) err-insufficient-balance)
    
    ;; Update treasury balance
    (var-set treasury-balance (- (var-get treasury-balance) amount))
    
    ;; Transfer funds
    (try! (as-contract (stx-transfer? amount tx-sender recipient)))
    
    ;; Log transaction
    (map-set treasury-transactions (var-get next-tx-id)
      {
        tx-type: "proposal-payout",
        amount: amount,
        member: recipient,
        height: stacks-block-height,
        proposal-id: (some proposal-id)
      }
    )
    (var-set next-tx-id (+ (var-get next-tx-id) u1))
    
    (ok true)
  )
)

;; Deposit funds to treasury
(define-public (deposit-treasury (amount uint))
  (let
    (
      (sender tx-sender)
    )
    (asserts! (> amount u0) err-invalid-amount)
    
    ;; Transfer funds to contract
    (try! (stx-transfer? amount sender (as-contract tx-sender)))
    
    ;; Update treasury balance
    (var-set treasury-balance (+ (var-get treasury-balance) amount))
    
    ;; Update member reputation if they're a member
    (match (map-get? members sender)
      member-data
      (map-set members sender
        (merge member-data
          {
            reputation: (+ (get reputation member-data) (/ amount u10000)),
            last-activity: stacks-block-height
          }
        )
      )
      true ;; Non-members can still donate
    )
    
    ;; Log transaction
    (map-set treasury-transactions (var-get next-tx-id)
      {
        tx-type: "deposit",
        amount: amount,
        member: sender,
        height: stacks-block-height,
        proposal-id: none
      }
    )
    (var-set next-tx-id (+ (var-get next-tx-id) u1))
    
    (ok true)
  )
)

;; Upgrade member tier (internal function)
(define-public (upgrade-member-tier (member principal))
  (let
    (
      (member-data (unwrap! (map-get? members member) err-not-member))
      (reputation (get reputation member-data))
      (current-tier (get tier member-data))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (let
      (
        (new-tier
          (if (>= reputation u1000)
            tier-legend
            (if (>= reputation u500)
              tier-elite
              (if (>= reputation u200)
                tier-veteran
                tier-recruit
              )
            )
          )
        )
      )
      (if (> new-tier current-tier)
        (begin
          (map-set members member
            (merge member-data { tier: new-tier })
          )
          (ok new-tier)
        )
        (ok current-tier)
      )
    )
  )
)

;; Read-only functions

;; Get member information
(define-read-only (get-member-info (member principal))
  (map-get? members member)
)

;; Get proposal information
(define-read-only (get-proposal-info (proposal-id uint))
  (map-get? proposals proposal-id)
)

;; Get treasury balance
(define-read-only (get-treasury-balance)
  (var-get treasury-balance)
)

;; Get guild statistics
(define-read-only (get-guild-stats)
  {
    total-members: (var-get total-members),
    treasury-balance: (var-get treasury-balance),
    next-proposal-id: (var-get next-proposal-id),
    guild-name: (var-get guild-name)
  }
)

;; Calculate voting power based on tier and reputation
(define-read-only (calculate-voting-power (member-data { stake: uint, reputation: uint, tier: uint, join-height: uint, last-activity: uint, total-votes: uint, proposals-created: uint }))
  (let
    (
      (base-power (get tier member-data))
      (reputation-bonus (/ (get reputation member-data) u100))
    )
    (+ base-power reputation-bonus)
  )
)

;; Check if proposal has quorum
(define-read-only (has-quorum (proposal-id uint))
  (match (map-get? proposals proposal-id)
    proposal-data
    (let
      (
        (total-votes (+ (get votes-for proposal-data) (get votes-against proposal-data)))
        (required-votes (/ (* (var-get total-members) quorum-percentage) u100))
      )
      (>= total-votes required-votes)
    )
    false
  )
)

;; Get vote information for a member on a proposal
(define-read-only (get-vote-info (proposal-id uint) (voter principal))
  (map-get? proposal-votes { proposal-id: proposal-id, voter: voter })
)

;; Get treasury transaction
(define-read-only (get-treasury-transaction (tx-id uint))
  (map-get? treasury-transactions tx-id)
)

;; title: guild-dao
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

