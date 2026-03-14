;; ESG Certification Smart Contract
;; Manages company ESG scores, auditor credentials, and certification tiers

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-invalid-score (err u104))
(define-constant err-not-registered (err u105))
(define-constant err-invalid-tier (err u106))
(define-constant err-auditor-inactive (err u107))
(define-constant err-company-inactive (err u108))

;; Certification tier constants
(define-constant tier-none u0)
(define-constant tier-bronze u1)
(define-constant tier-silver u2)
(define-constant tier-gold u3)
(define-constant tier-platinum u4)

;; Score thresholds
(define-constant bronze-threshold u60)
(define-constant silver-threshold u70)
(define-constant gold-threshold u80)
(define-constant platinum-threshold u90)

;; Data Variables
(define-data-var total-companies uint u0)
(define-data-var total-auditors uint u0)
(define-data-var total-audits uint u0)

;; Data Maps

;; Company registration and profile
(define-map companies
  principal
  {
    name: (string-ascii 100),
    registered-at: uint,
    active: bool,
    industry: (string-ascii 50),
    location: (string-ascii 50)
  }
)

;; ESG scores for each company
(define-map company-scores
  principal
  {
    environmental-score: uint,
    social-score: uint,
    governance-score: uint,
    overall-score: uint,
    last-updated: uint,
    last-auditor: principal
  }
)

;; Certification status
(define-map company-certifications
  principal
  {
    tier: uint,
    certified-at: uint,
    expires-at: uint,
    audit-count: uint
  }
)

;; Auditor credentials
(define-map auditors
  principal
  {
    name: (string-ascii 100),
    registered-at: uint,
    active: bool,
    audits-completed: uint,
    specialization: (string-ascii 50)
  }
)

;; Audit history tracking
(define-map audit-records
  uint
  {
    company: principal,
    auditor: principal,
    audit-date: uint,
    environmental-score: uint,
    social-score: uint,
    governance-score: uint,
    overall-score: uint,
    notes: (string-ascii 200)
  }
)

;; Company audit history index
(define-map company-audit-index
  { company: principal, index: uint }
  uint
)

;; Private Functions

;; Calculate overall score from three dimensions
(define-private (calculate-overall-score (env uint) (soc uint) (gov uint))
  (/ (+ (+ env soc) gov) u3)
)

;; Determine certification tier based on overall score
(define-private (determine-tier (score uint))
  (if (>= score platinum-threshold)
    tier-platinum
    (if (>= score gold-threshold)
      tier-gold
      (if (>= score silver-threshold)
        tier-silver
        (if (>= score bronze-threshold)
          tier-bronze
          tier-none
        )
      )
    )
  )
)

;; Validate score is between 0 and 100
(define-private (is-valid-score (score uint))
  (and (>= score u0) (<= score u100))
)

;; Check if company is registered and active
(define-private (is-company-active (company principal))
  (match (map-get? companies company)
    comp (get active comp)
    false
  )
)

;; Check if auditor is registered and active
(define-private (is-auditor-active (auditor principal))
  (match (map-get? auditors auditor)
    aud (get active aud)
    false
  )
)

;; Public Functions - Company Management

;; Register a new company
(define-public (register-company (name (string-ascii 100)) (industry (string-ascii 50)) (location (string-ascii 50)))
  (let
    (
      (company tx-sender)
      (current-height stacks-block-height)
    )
    (asserts! (is-none (map-get? companies company)) err-already-exists)
    (map-set companies company {
      name: name,
      registered-at: current-height,
      active: true,
      industry: industry,
      location: location
    })
    (map-set company-scores company {
      environmental-score: u0,
      social-score: u0,
      governance-score: u0,
      overall-score: u0,
      last-updated: u0,
      last-auditor: tx-sender
    })
    (map-set company-certifications company {
      tier: tier-none,
      certified-at: u0,
      expires-at: u0,
      audit-count: u0
    })
    (var-set total-companies (+ (var-get total-companies) u1))
    (ok true)
  )
)

;; Update company profile
(define-public (update-company-profile (name (string-ascii 100)) (industry (string-ascii 50)) (location (string-ascii 50)))
  (let
    (
      (company tx-sender)
      (existing (unwrap! (map-get? companies company) err-not-found))
    )
    (map-set companies company (merge existing {
      name: name,
      industry: industry,
      location: location
    }))
    (ok true)
  )
)

;; Deactivate company
(define-public (deactivate-company (company principal))
  (let
    (
      (existing (unwrap! (map-get? companies company) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set companies company (merge existing { active: false }))
    (ok true)
  )
)

;; Public Functions - Auditor Management

;; Register a new auditor (only contract owner)
(define-public (register-auditor (auditor principal) (name (string-ascii 100)) (specialization (string-ascii 50)))
  (let
    (
      (current-height stacks-block-height)
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-none (map-get? auditors auditor)) err-already-exists)
    (map-set auditors auditor {
      name: name,
      registered-at: current-height,
      active: true,
      audits-completed: u0,
      specialization: specialization
    })
    (var-set total-auditors (+ (var-get total-auditors) u1))
    (ok true)
  )
)

;; Deactivate auditor
(define-public (deactivate-auditor (auditor principal))
  (let
    (
      (existing (unwrap! (map-get? auditors auditor) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set auditors auditor (merge existing { active: false }))
    (ok true)
  )
)

;; Reactivate auditor
(define-public (reactivate-auditor (auditor principal))
  (let
    (
      (existing (unwrap! (map-get? auditors auditor) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set auditors auditor (merge existing { active: true }))
    (ok true)
  )
)

;; Public Functions - Scoring and Certification

;; Submit ESG scores for a company
(define-public (submit-esg-scores 
    (company principal) 
    (env-score uint) 
    (soc-score uint) 
    (gov-score uint)
    (notes (string-ascii 200))
  )
  (let
    (
      (auditor tx-sender)
      (current-height stacks-block-height)
      (overall (calculate-overall-score env-score soc-score gov-score))
      (new-tier (determine-tier overall))
      (existing-cert (unwrap! (map-get? company-certifications company) err-not-registered))
      (audit-id (var-get total-audits))
      (current-audit-count (get audit-count existing-cert))
      (auditor-data (unwrap! (map-get? auditors auditor) err-unauthorized))
    )
    ;; Validations
    (asserts! (is-auditor-active auditor) err-auditor-inactive)
    (asserts! (is-company-active company) err-company-inactive)
    (asserts! (is-valid-score env-score) err-invalid-score)
    (asserts! (is-valid-score soc-score) err-invalid-score)
    (asserts! (is-valid-score gov-score) err-invalid-score)
    
    ;; Update company scores
    (map-set company-scores company {
      environmental-score: env-score,
      social-score: soc-score,
      governance-score: gov-score,
      overall-score: overall,
      last-updated: current-height,
      last-auditor: auditor
    })
    
    ;; Update certification
    (map-set company-certifications company {
      tier: new-tier,
      certified-at: current-height,
      expires-at: (+ current-height u52560), ;; Approximately 1 year in blocks
      audit-count: (+ current-audit-count u1)
    })
    
    ;; Record audit history
    (map-set audit-records audit-id {
      company: company,
      auditor: auditor,
      audit-date: current-height,
      environmental-score: env-score,
      social-score: soc-score,
      governance-score: gov-score,
      overall-score: overall,
      notes: notes
    })
    
    ;; Index audit for company
    (map-set company-audit-index 
      { company: company, index: current-audit-count }
      audit-id
    )
    
    ;; Update auditor stats
    (map-set auditors auditor (merge auditor-data {
      audits-completed: (+ (get audits-completed auditor-data) u1)
    }))
    
    ;; Increment total audits
    (var-set total-audits (+ audit-id u1))
    
    (ok new-tier)
  )
)

;; Read-only Functions - Company Queries

;; Get company profile
(define-read-only (get-company-profile (company principal))
  (map-get? companies company)
)

;; Get company ESG scores
(define-read-only (get-company-scores (company principal))
  (map-get? company-scores company)
)

;; Get company certification
(define-read-only (get-company-certification (company principal))
  (map-get? company-certifications company)
)

;; Get company environmental score
(define-read-only (get-environmental-score (company principal))
  (match (map-get? company-scores company)
    scores (ok (get environmental-score scores))
    err-not-found
  )
)

;; Get company social score
(define-read-only (get-social-score (company principal))
  (match (map-get? company-scores company)
    scores (ok (get social-score scores))
    err-not-found
  )
)

;; Get company governance score
(define-read-only (get-governance-score (company principal))
  (match (map-get? company-scores company)
    scores (ok (get governance-score scores))
    err-not-found
  )
)

;; Get company overall score
(define-read-only (get-overall-score (company principal))
  (match (map-get? company-scores company)
    scores (ok (get overall-score scores))
    err-not-found
  )
)

;; Get certification tier
(define-read-only (get-certification-tier (company principal))
  (match (map-get? company-certifications company)
    cert (ok (get tier cert))
    err-not-found
  )
)

;; Check if certification is valid (not expired)
(define-read-only (is-certification-valid (company principal))
  (match (map-get? company-certifications company)
    cert (ok (and 
      (> (get tier cert) tier-none)
      (> (get expires-at cert) stacks-block-height)
    ))
    err-not-found
  )
)

;; Read-only Functions - Auditor Queries

;; Get auditor profile
(define-read-only (get-auditor-profile (auditor principal))
  (map-get? auditors auditor)
)

;; Get auditor audit count
(define-read-only (get-auditor-audit-count (auditor principal))
  (match (map-get? auditors auditor)
    aud (ok (get audits-completed aud))
    err-not-found
  )
)

;; Read-only Functions - Audit History

;; Get specific audit record
(define-read-only (get-audit-record (audit-id uint))
  (map-get? audit-records audit-id)
)

;; Get company audit by index
(define-read-only (get-company-audit-by-index (company principal) (index uint))
  (match (map-get? company-audit-index { company: company, index: index })
    audit-id (map-get? audit-records audit-id)
    none
  )
)

;; Read-only Functions - Statistics

;; Get total companies registered
(define-read-only (get-total-companies)
  (ok (var-get total-companies))
)

;; Get total auditors registered
(define-read-only (get-total-auditors)
  (ok (var-get total-auditors))
)

;; Get total audits conducted
(define-read-only (get-total-audits)
  (ok (var-get total-audits))
)

;; Get contract owner
(define-read-only (get-contract-owner)
  (ok contract-owner)
)

;; Utility read-only functions

;; Get tier name as string
(define-read-only (get-tier-name (tier uint))
  (if (is-eq tier tier-platinum)
    (ok "Platinum")
    (if (is-eq tier tier-gold)
      (ok "Gold")
      (if (is-eq tier tier-silver)
        (ok "Silver")
        (if (is-eq tier tier-bronze)
          (ok "Bronze")
          (ok "None")
        )
      )
    )
  )
)

;; Check if score meets minimum threshold for any certification
(define-read-only (meets-certification-threshold (score uint))
  (ok (>= score bronze-threshold))
)

;; title: esg-certification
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

