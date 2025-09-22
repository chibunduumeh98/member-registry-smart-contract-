;; ZENITH COLLECTIVE REGISTRY SMART CONTRACT
;;
;; A sophisticated blockchain-based membership management system that enables
;; organizations to maintain decentralized member registries with hierarchical
;; access controls, contribution tracking, and reputation scoring. The system
;; provides transparent governance participation through cryptographically
;; secured membership verification and activity-based reputation mechanisms.

(define-constant registry-administrator tx-sender)

;; Error Constants
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-MEMBER-ALREADY-EXISTS (err u101))
(define-constant ERR-MEMBER-NOT-FOUND (err u102))
(define-constant ERR-INVALID-TIER (err u103))
(define-constant ERR-INSUFFICIENT-REPUTATION (err u104))
(define-constant ERR-REGISTRY-LOCKED (err u105))
(define-constant ERR-MALFORMED-INPUT (err u106))

;; Configuration Constants
(define-constant maximum-member-name-length u100)
(define-constant minimum-reputation-score u100)
(define-constant tier-advancement-threshold u1000)

;; System State
(define-data-var total-members-registered uint u0)
(define-data-var registry-emergency-lock bool false)
(define-data-var next-activity-sequence uint u1)

;; Member Profile Registry
(define-map member-profiles
  { member-identity: principal }
  {
    display-name: (string-ascii 100),
    membership-tier: (string-ascii 20),
    registration-timestamp: uint,
    reputation-score: uint,
    total-contributions: uint,
    governance-participation: uint,
    profile-status: (string-ascii 15),
    last-activity: uint,
    referral-count: uint
  }
)

;; Membership Tier Configuration
(define-map tier-configuration
  { tier-name: (string-ascii 20) }
  {
    minimum-reputation: uint,
    governance-weight: uint,
    access-permissions: (list 10 (string-ascii 30)),
    advancement-requirements: uint,
    tier-benefits: (string-ascii 200)
  }
)

;; Activity Tracking Ledger
(define-map activity-ledger
  { activity-sequence: uint }
  {
    member-identity: principal,
    activity-type: (string-ascii 30),
    contribution-value: uint,
    timestamp: uint,
    verification-status: (string-ascii 15)
  }
)

;; Validation Functions
(define-private (validate-member-name (name (string-ascii 100)))
  (and (> (len name) u0) (<= (len name) maximum-member-name-length))
)

(define-private (validate-tier-name (tier (string-ascii 20)))
  (or (is-eq tier "bronze") (is-eq tier "silver") (is-eq tier "gold") (is-eq tier "platinum"))
)

(define-private (validate-activity-type (activity (string-ascii 30)))
  (or (is-eq activity "proposal-submission") (is-eq activity "voting-participation") 
      (is-eq activity "community-contribution") (is-eq activity "referral-bonus"))
)

(define-private (validate-profile-status (status (string-ascii 15)))
  (or (is-eq status "active") (is-eq status "suspended") (is-eq status "probation"))
)

;; Authorization Functions
(define-private (verify-administrator)
  (is-eq tx-sender registry-administrator)
)

(define-private (verify-registry-operational)
  (not (var-get registry-emergency-lock))
)

(define-private (verify-member-exists (member principal))
  (is-some (map-get? member-profiles { member-identity: member }))
)

;; Read-Only Functions
(define-read-only (get-member-profile (member principal))
  (map-get? member-profiles { member-identity: member })
)

(define-read-only (get-tier-configuration (tier (string-ascii 20)))
  (map-get? tier-configuration { tier-name: tier })
)

(define-read-only (get-activity-record (sequence uint))
  (map-get? activity-ledger { activity-sequence: sequence })
)

(define-read-only (get-total-members)
  (var-get total-members-registered)
)

(define-read-only (get-registry-status)
  (var-get registry-emergency-lock)
)

(define-read-only (check-member-tier-eligibility (member principal) (target-tier (string-ascii 20)))
  (match (map-get? member-profiles { member-identity: member })
    profile (match (map-get? tier-configuration { tier-name: target-tier })
      tier-config (>= (get reputation-score profile) (get minimum-reputation tier-config))
      false)
    false)
)

;; Initialize System
(define-public (initialize-registry)
  (begin
    (asserts! (verify-administrator) ERR-UNAUTHORIZED-ACCESS)
    
    ;; Configure membership tiers
    (map-set tier-configuration { tier-name: "bronze" }
      { minimum-reputation: u100, governance-weight: u1, 
        access-permissions: (list "basic-voting"), 
        advancement-requirements: u500, tier-benefits: "Basic membership benefits" })
    
    (map-set tier-configuration { tier-name: "silver" }
      { minimum-reputation: u500, governance-weight: u3, 
        access-permissions: (list "proposal-creation" "advanced-voting"), 
        advancement-requirements: u1500, tier-benefits: "Enhanced governance privileges" })
    
    (map-set tier-configuration { tier-name: "gold" }
      { minimum-reputation: u1500, governance-weight: u5, 
        access-permissions: (list "committee-participation" "priority-support"), 
        advancement-requirements: u3000, tier-benefits: "Leadership opportunities" })
    
    (map-set tier-configuration { tier-name: "platinum" }
      { minimum-reputation: u3000, governance-weight: u10, 
        access-permissions: (list "executive-decisions" "treasury-access"), 
        advancement-requirements: u10000, tier-benefits: "Full governance authority" })
    
    (ok true)
  )
)

;; Member Registration
(define-public (register-member (display-name (string-ascii 100)))
  (begin
    (asserts! (verify-registry-operational) ERR-REGISTRY-LOCKED)
    (asserts! (validate-member-name display-name) ERR-MALFORMED-INPUT)
    (asserts! (not (verify-member-exists tx-sender)) ERR-MEMBER-ALREADY-EXISTS)
    
    (map-set member-profiles
      { member-identity: tx-sender }
      {
        display-name: display-name,
        membership-tier: "bronze",
        registration-timestamp: block-height,
        reputation-score: minimum-reputation-score,
        total-contributions: u0,
        governance-participation: u0,
        profile-status: "active",
        last-activity: block-height,
        referral-count: u0
      }
    )
    
    (var-set total-members-registered (+ (var-get total-members-registered) u1))
    (ok true)
  )
)

;; Update Member Information
(define-public (update-member-profile (new-name (string-ascii 100)))
  (let ((existing-profile (map-get? member-profiles { member-identity: tx-sender })))
    (asserts! (verify-registry-operational) ERR-REGISTRY-LOCKED)
    (asserts! (validate-member-name new-name) ERR-MALFORMED-INPUT)
    
    (match existing-profile
      profile (begin
        (map-set member-profiles
          { member-identity: tx-sender }
          (merge profile { 
            display-name: new-name, 
            last-activity: block-height 
          })
        )
        (ok true)
      )
      ERR-MEMBER-NOT-FOUND
    )
  )
)

;; Record Member Activity
(define-public (record-member-activity 
  (member principal)
  (activity-type (string-ascii 30))
  (contribution-value uint)
)
  (let ((sequence (var-get next-activity-sequence)))
    (asserts! (verify-administrator) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (verify-registry-operational) ERR-REGISTRY-LOCKED)
    (asserts! (verify-member-exists member) ERR-MEMBER-NOT-FOUND)
    (asserts! (validate-activity-type activity-type) ERR-MALFORMED-INPUT)
    
    (map-set activity-ledger
      { activity-sequence: sequence }
      {
        member-identity: member,
        activity-type: activity-type,
        contribution-value: contribution-value,
        timestamp: block-height,
        verification-status: "verified"
      }
    )
    
    (var-set next-activity-sequence (+ sequence u1))
    (try! (update-member-reputation member contribution-value))
    (ok sequence)
  )
)

;; Update Reputation
(define-private (update-member-reputation (member principal) (points uint))
  (match (map-get? member-profiles { member-identity: member })
    profile (begin
      (map-set member-profiles
        { member-identity: member }
        (merge profile {
          reputation-score: (+ (get reputation-score profile) points),
          total-contributions: (+ (get total-contributions profile) u1),
          last-activity: block-height
        })
      )
      (ok true)
    )
    ERR-MEMBER-NOT-FOUND
  )
)

;; Tier Advancement
(define-public (advance-member-tier (target-tier (string-ascii 20)))
  (let ((member-profile (map-get? member-profiles { member-identity: tx-sender })))
    (asserts! (verify-registry-operational) ERR-REGISTRY-LOCKED)
    (asserts! (validate-tier-name target-tier) ERR-INVALID-TIER)
    
    (match member-profile
      profile (begin
        (asserts! (check-member-tier-eligibility tx-sender target-tier) ERR-INSUFFICIENT-REPUTATION)
        
        (map-set member-profiles
          { member-identity: tx-sender }
          (merge profile { 
            membership-tier: target-tier,
            last-activity: block-height 
          })
        )
        (ok true)
      )
      ERR-MEMBER-NOT-FOUND
    )
  )
)

;; Administrative Functions
(define-public (suspend-member (member principal))
  (let ((member-profile (map-get? member-profiles { member-identity: member })))
    (asserts! (verify-administrator) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (verify-registry-operational) ERR-REGISTRY-LOCKED)
    
    (match member-profile
      profile (begin
        (map-set member-profiles
          { member-identity: member }
          (merge profile { profile-status: "suspended" })
        )
        (ok true)
      )
      ERR-MEMBER-NOT-FOUND
    )
  )
)

(define-public (reactivate-member (member principal))
  (let ((member-profile (map-get? member-profiles { member-identity: member })))
    (asserts! (verify-administrator) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (verify-registry-operational) ERR-REGISTRY-LOCKED)
    
    (match member-profile
      profile (begin
        (map-set member-profiles
          { member-identity: member }
          (merge profile { profile-status: "active" })
        )
        (ok true)
      )
      ERR-MEMBER-NOT-FOUND
    )
  )
)

;; Emergency Controls
(define-public (enable-registry-lock)
  (begin
    (asserts! (verify-administrator) ERR-UNAUTHORIZED-ACCESS)
    (var-set registry-emergency-lock true)
    (ok true)
  )
)

(define-public (disable-registry-lock)
  (begin
    (asserts! (verify-administrator) ERR-UNAUTHORIZED-ACCESS)
    (var-set registry-emergency-lock false)
    (ok true)
  )
)