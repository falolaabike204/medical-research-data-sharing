;; Medical Research Collaboration Manager Contract
;; Manages participant consent, IP agreements, and publication coordination

;; Define error codes
(define-constant ERR_UNAUTHORIZED (err u201))
(define-constant ERR_NOT_FOUND (err u202))
(define-constant ERR_INVALID_STATUS (err u203))
(define-constant ERR_ALREADY_EXISTS (err u204))
(define-constant ERR_INVALID_PARTICIPANT (err u205))
(define-constant ERR_AGREEMENT_LOCKED (err u206))
(define-constant ERR_INVALID_CONSENT (err u207))
(define-constant ERR_PUBLICATION_EXISTS (err u208))

;; Define contract owner
(define-constant CONTRACT_OWNER tx-sender)

;; Define participant types
(define-constant PARTICIPANT_RESEARCHER u1)
(define-constant PARTICIPANT_INSTITUTION u2)
(define-constant PARTICIPANT_PATIENT u3)
(define-constant PARTICIPANT_ORGANIZATION u4)

;; Define agreement statuses
(define-constant AGREEMENT_DRAFT u1)
(define-constant AGREEMENT_PENDING u2)
(define-constant AGREEMENT_ACTIVE u3)
(define-constant AGREEMENT_EXPIRED u4)
(define-constant AGREEMENT_TERMINATED u5)

;; Define consent types
(define-constant CONSENT_DATA_USE u1)
(define-constant CONSENT_DATA_SHARING u2)
(define-constant CONSENT_PUBLICATION u3)
(define-constant CONSENT_COMMERCIALIZATION u4)

;; Define publication statuses
(define-constant PUBLICATION_PLANNED u1)
(define-constant PUBLICATION_IN_PROGRESS u2)
(define-constant PUBLICATION_SUBMITTED u3)
(define-constant PUBLICATION_PUBLISHED u4)
(define-constant PUBLICATION_RETRACTED u5)

;; Participant registry
(define-map participants
  { participant: principal }
  {
    name: (string-ascii 128),
    participant-type: uint,
    institution: (string-ascii 128),
    contact-email: (string-ascii 128),
    specialization: (string-ascii 256),
    registered-at: uint,
    verified: bool,
    reputation-score: uint
  }
)

;; Consent management
(define-map participant-consents
  { participant: principal, consent-type: uint, dataset-id: uint }
  {
    granted: bool,
    granted-at: uint,
    expires-at: (optional uint),
    consent-hash: (buff 32),
    restrictions: (string-ascii 512),
    updated-at: uint
  }
)

;; IP sharing agreements
(define-map ip-agreements
  { agreement-id: uint }
  {
    title: (string-ascii 256),
    parties: (list 10 principal),
    lead-researcher: principal,
    dataset-ids: (list 20 uint),
    ip-terms: (string-ascii 1024),
    revenue-sharing: (list 10 uint),
    status: uint,
    created-at: uint,
    signed-at: (optional uint),
    expires-at: (optional uint),
    agreement-hash: (buff 32)
  }
)

;; Agreement signatures
(define-map agreement-signatures
  { agreement-id: uint, signer: principal }
  {
    signed: bool,
    signed-at: uint,
    signature-hash: (buff 32)
  }
)

;; Publication records
(define-map publications
  { publication-id: uint }
  {
    title: (string-ascii 256),
    authors: (list 20 principal),
    journal: (string-ascii 128),
    doi: (string-ascii 128),
    dataset-ids: (list 10 uint),
    agreement-id: uint,
    status: uint,
    submitted-at: (optional uint),
    published-at: (optional uint),
    citation-count: uint,
    open-access: bool
  }
)

;; Publication coordination queue
(define-map publication-queue
  { queue-id: uint }
  {
    publication-id: uint,
    coordinator: principal,
    priority: uint,
    deadline: uint,
    notes: (string-ascii 512),
    created-at: uint
  }
)

;; Counters
(define-data-var agreement-counter uint u0)
(define-data-var publication-counter uint u0)
(define-data-var queue-counter uint u0)

;; Event helper functions
(define-private (emit-participant-registered (participant principal) (participant-type uint))
  (print { event: "participant-registered", participant: participant, type: participant-type })
)

(define-private (emit-agreement-created (agreement-id uint) (lead-researcher principal))
  (print { event: "agreement-created", agreement-id: agreement-id, lead: lead-researcher })
)

(define-private (emit-publication-submitted (publication-id uint) (journal (string-ascii 128)))
  (print { event: "publication-submitted", publication-id: publication-id, journal: journal })
)

;; Register new participant
(define-public (register-participant
    (name (string-ascii 128))
    (participant-type uint)
    (institution (string-ascii 128))
    (contact-email (string-ascii 128))
    (specialization (string-ascii 256))
  )
  (let (
    (current-time (unwrap-panic (get-block-info? time (- block-height u1))))
  )
    ;; Validate participant type
    (asserts! (or (is-eq participant-type PARTICIPANT_RESEARCHER)
                  (is-eq participant-type PARTICIPANT_INSTITUTION)
                  (is-eq participant-type PARTICIPANT_PATIENT)
                  (is-eq participant-type PARTICIPANT_ORGANIZATION)) ERR_INVALID_PARTICIPANT)
    
    ;; Check if already registered
    (asserts! (is-none (map-get? participants { participant: tx-sender })) ERR_ALREADY_EXISTS)
    
    ;; Register participant
    (map-set participants
      { participant: tx-sender }
      {
        name: name,
        participant-type: participant-type,
        institution: institution,
        contact-email: contact-email,
        specialization: specialization,
        registered-at: current-time,
        verified: false,
        reputation-score: u0
      }
    )
    
    ;; Emit event
    (emit-participant-registered tx-sender participant-type)
    
    (ok true)
  )
)

;; Grant consent for data use
(define-public (grant-consent
    (consent-type uint)
    (dataset-id uint)
    (expires-at (optional uint))
    (consent-hash (buff 32))
    (restrictions (string-ascii 512))
  )
  (let (
    (current-time (unwrap-panic (get-block-info? time (- block-height u1))))
  )
    ;; Validate consent type
    (asserts! (or (is-eq consent-type CONSENT_DATA_USE)
                  (is-eq consent-type CONSENT_DATA_SHARING)
                  (is-eq consent-type CONSENT_PUBLICATION)
                  (is-eq consent-type CONSENT_COMMERCIALIZATION)) ERR_INVALID_CONSENT)
    
    ;; Check if participant is registered
    (asserts! (is-some (map-get? participants { participant: tx-sender })) ERR_INVALID_PARTICIPANT)
    
    ;; Grant consent
    (map-set participant-consents
      { participant: tx-sender, consent-type: consent-type, dataset-id: dataset-id }
      {
        granted: true,
        granted-at: current-time,
        expires-at: expires-at,
        consent-hash: consent-hash,
        restrictions: restrictions,
        updated-at: current-time
      }
    )
    
    (ok true)
  )
)

;; Revoke consent
(define-public (revoke-consent (consent-type uint) (dataset-id uint))
  (let (
    (current-time (unwrap-panic (get-block-info? time (- block-height u1))))
    (existing-consent (map-get? participant-consents 
      { participant: tx-sender, consent-type: consent-type, dataset-id: dataset-id }))
  )
    ;; Check if consent exists
    (asserts! (is-some existing-consent) ERR_NOT_FOUND)
    
    ;; Revoke consent
    (map-set participant-consents
      { participant: tx-sender, consent-type: consent-type, dataset-id: dataset-id }
      (merge (unwrap-panic existing-consent) {
        granted: false,
        updated-at: current-time
      })
    )
    
    (ok true)
  )
)

;; Create IP sharing agreement
(define-public (create-ip-agreement
    (title (string-ascii 256))
    (parties (list 10 principal))
    (dataset-ids (list 20 uint))
    (ip-terms (string-ascii 1024))
    (revenue-sharing (list 10 uint))
    (expires-at (optional uint))
    (agreement-hash (buff 32))
  )
  (let (
    (new-id (+ (var-get agreement-counter) u1))
    (current-time (unwrap-panic (get-block-info? time (- block-height u1))))
  )
    ;; Check if participant is registered
    (asserts! (is-some (map-get? participants { participant: tx-sender })) ERR_INVALID_PARTICIPANT)
    
    ;; Validate revenue sharing percentages (should sum to 100)
    (asserts! (is-eq (fold + revenue-sharing u0) u100) ERR_INVALID_STATUS)
    
    ;; Create agreement
    (map-set ip-agreements
      { agreement-id: new-id }
      {
        title: title,
        parties: parties,
        lead-researcher: tx-sender,
        dataset-ids: dataset-ids,
        ip-terms: ip-terms,
        revenue-sharing: revenue-sharing,
        status: AGREEMENT_DRAFT,
        created-at: current-time,
        signed-at: none,
        expires-at: expires-at,
        agreement-hash: agreement-hash
      }
    )
    
    ;; Update counter
    (var-set agreement-counter new-id)
    
    ;; Emit event
    (emit-agreement-created new-id tx-sender)
    
    (ok new-id)
  )
)

;; Sign IP agreement
(define-public (sign-agreement (agreement-id uint) (signature-hash (buff 32)))
  (let (
    (agreement (unwrap! (map-get? ip-agreements { agreement-id: agreement-id }) ERR_NOT_FOUND))
    (current-time (unwrap-panic (get-block-info? time (- block-height u1))))
  )
    ;; Check if signer is in the parties list
    (asserts! (is-some (index-of (get parties agreement) tx-sender)) ERR_UNAUTHORIZED)
    
    ;; Check agreement status
    (asserts! (or (is-eq (get status agreement) AGREEMENT_DRAFT)
                  (is-eq (get status agreement) AGREEMENT_PENDING)) ERR_INVALID_STATUS)
    
    ;; Record signature
    (map-set agreement-signatures
      { agreement-id: agreement-id, signer: tx-sender }
      {
        signed: true,
        signed-at: current-time,
        signature-hash: signature-hash
      }
    )
    
    ;; Check if all parties have signed
    (let (
      (all-signed (check-all-parties-signed agreement-id (get parties agreement)))
    )
      (if all-signed
        ;; Activate agreement if all signed
        (map-set ip-agreements
          { agreement-id: agreement-id }
          (merge agreement {
            status: AGREEMENT_ACTIVE,
            signed-at: (some current-time)
          })
        )
        ;; Update to pending if not all signed
        (map-set ip-agreements
          { agreement-id: agreement-id }
          (merge agreement {
            status: AGREEMENT_PENDING
          })
        )
      )
    )
    
    (ok true)
  )
)

;; Helper to check if all parties signed
(define-private (check-all-parties-signed (agreement-id uint) (parties (list 10 principal)))
  (fold check-party-signed parties true)
)

;; Helper to check individual party signature
(define-private (check-party-signed (party principal) (all-signed bool))
  (if all-signed
    (let (
      (signature (map-get? agreement-signatures { agreement-id: u0, signer: party }))
    )
      (match signature
        sig (get signed sig)
        false
      )
    )
    false
  )
)

;; Create publication record
(define-public (create-publication
    (title (string-ascii 256))
    (authors (list 20 principal))
    (journal (string-ascii 128))
    (dataset-ids (list 10 uint))
    (agreement-id uint)
    (open-access bool)
  )
  (let (
    (new-id (+ (var-get publication-counter) u1))
    (current-time (unwrap-panic (get-block-info? time (- block-height u1))))
    (agreement (map-get? ip-agreements { agreement-id: agreement-id }))
  )
    ;; Check if participant is registered
    (asserts! (is-some (map-get? participants { participant: tx-sender })) ERR_INVALID_PARTICIPANT)
    
    ;; Check if agreement exists and is active
    (asserts! (is-some agreement) ERR_NOT_FOUND)
    (asserts! (is-eq (get status (unwrap-panic agreement)) AGREEMENT_ACTIVE) ERR_INVALID_STATUS)
    
    ;; Check if author is in agreement parties
    (asserts! (is-some (index-of (get parties (unwrap-panic agreement)) tx-sender)) ERR_UNAUTHORIZED)
    
    ;; Create publication
    (map-set publications
      { publication-id: new-id }
      {
        title: title,
        authors: authors,
        journal: journal,
        doi: "",
        dataset-ids: dataset-ids,
        agreement-id: agreement-id,
        status: PUBLICATION_PLANNED,
        submitted-at: none,
        published-at: none,
        citation-count: u0,
        open-access: open-access
      }
    )
    
    ;; Update counter
    (var-set publication-counter new-id)
    
    (ok new-id)
  )
)

;; Submit publication to journal
(define-public (submit-publication (publication-id uint) (doi (string-ascii 128)))
  (let (
    (publication (unwrap! (map-get? publications { publication-id: publication-id }) ERR_NOT_FOUND))
    (current-time (unwrap-panic (get-block-info? time (- block-height u1))))
  )
    ;; Check if submitter is one of the authors
    (asserts! (is-some (index-of (get authors publication) tx-sender)) ERR_UNAUTHORIZED)
    
    ;; Check status
    (asserts! (or (is-eq (get status publication) PUBLICATION_PLANNED)
                  (is-eq (get status publication) PUBLICATION_IN_PROGRESS)) ERR_INVALID_STATUS)
    
    ;; Update publication
    (map-set publications
      { publication-id: publication-id }
      (merge publication {
        doi: doi,
        status: PUBLICATION_SUBMITTED,
        submitted-at: (some current-time)
      })
    )
    
    ;; Emit event
    (emit-publication-submitted publication-id (get journal publication))
    
    (ok true)
  )
)

;; Mark publication as published
(define-public (mark-publication-published (publication-id uint))
  (let (
    (publication (unwrap! (map-get? publications { publication-id: publication-id }) ERR_NOT_FOUND))
    (current-time (unwrap-panic (get-block-info? time (- block-height u1))))
  )
    ;; Check if submitter is one of the authors
    (asserts! (is-some (index-of (get authors publication) tx-sender)) ERR_UNAUTHORIZED)
    
    ;; Check status
    (asserts! (is-eq (get status publication) PUBLICATION_SUBMITTED) ERR_INVALID_STATUS)
    
    ;; Update publication
    (map-set publications
      { publication-id: publication-id }
      (merge publication {
        status: PUBLICATION_PUBLISHED,
        published-at: (some current-time)
      })
    )
    
    (ok true)
  )
)

;; Add to publication coordination queue
(define-public (add-to-publication-queue
    (publication-id uint)
    (priority uint)
    (deadline uint)
    (notes (string-ascii 512))
  )
  (let (
    (new-queue-id (+ (var-get queue-counter) u1))
    (current-time (unwrap-panic (get-block-info? time (- block-height u1))))
    (publication (map-get? publications { publication-id: publication-id }))
  )
    ;; Check if publication exists
    (asserts! (is-some publication) ERR_NOT_FOUND)
    
    ;; Check if requester is one of the authors
    (asserts! (is-some (index-of (get authors (unwrap-panic publication)) tx-sender)) ERR_UNAUTHORIZED)
    
    ;; Add to queue
    (map-set publication-queue
      { queue-id: new-queue-id }
      {
        publication-id: publication-id,
        coordinator: tx-sender,
        priority: priority,
        deadline: deadline,
        notes: notes,
        created-at: current-time
      }
    )
    
    ;; Update counter
    (var-set queue-counter new-queue-id)
    
    (ok new-queue-id)
  )
)

;; Update citation count
(define-public (update-citation-count (publication-id uint) (new-count uint))
  (let (
    (publication (unwrap! (map-get? publications { publication-id: publication-id }) ERR_NOT_FOUND))
  )
    ;; Check if updater is one of the authors
    (asserts! (is-some (index-of (get authors publication) tx-sender)) ERR_UNAUTHORIZED)
    
    ;; Update citation count
    (map-set publications
      { publication-id: publication-id }
      (merge publication {
        citation-count: new-count
      })
    )
    
    (ok true)
  )
)

;; Verify participant (only contract owner)
(define-public (verify-participant (participant principal))
  (let (
    (participant-data (unwrap! (map-get? participants { participant: participant }) ERR_NOT_FOUND))
  )
    ;; Only contract owner can verify
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    
    ;; Update verification status
    (map-set participants
      { participant: participant }
      (merge participant-data {
        verified: true
      })
    )
    
    (ok true)
  )
)

;; Update reputation score (only contract owner)
(define-public (update-reputation-score (participant principal) (new-score uint))
  (let (
    (participant-data (unwrap! (map-get? participants { participant: participant }) ERR_NOT_FOUND))
  )
    ;; Only contract owner can update reputation
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    
    ;; Validate score (0-100)
    (asserts! (<= new-score u100) ERR_INVALID_STATUS)
    
    ;; Update reputation
    (map-set participants
      { participant: participant }
      (merge participant-data {
        reputation-score: new-score
      })
    )
    
    (ok true)
  )
)

;; Get participant information
(define-read-only (get-participant (participant principal))
  (map-get? participants { participant: participant })
)

;; Get consent status
(define-read-only (get-consent-status (participant principal) (consent-type uint) (dataset-id uint))
  (map-get? participant-consents { participant: participant, consent-type: consent-type, dataset-id: dataset-id })
)

;; Get IP agreement
(define-read-only (get-ip-agreement (agreement-id uint))
  (map-get? ip-agreements { agreement-id: agreement-id })
)

;; Get agreement signature
(define-read-only (get-agreement-signature (agreement-id uint) (signer principal))
  (map-get? agreement-signatures { agreement-id: agreement-id, signer: signer })
)

;; Get publication
(define-read-only (get-publication (publication-id uint))
  (map-get? publications { publication-id: publication-id })
)

;; Get publication queue item
(define-read-only (get-queue-item (queue-id uint))
  (map-get? publication-queue { queue-id: queue-id })
)

;; Check if participant is lead of specific agreement
(define-read-only (is-agreement-lead (agreement-id uint) (participant principal))
  (let (
    (agreement (map-get? ip-agreements { agreement-id: agreement-id }))
  )
    (match agreement
      data (is-eq participant (get lead-researcher data))
      false
    )
  )
)

;; Check if participant is author of specific publication
(define-read-only (is-publication-author (publication-id uint) (participant principal))
  (let (
    (publication (map-get? publications { publication-id: publication-id }))
  )
    (match publication
      data (is-some (index-of (get authors data) participant))
      false
    )
  )
)

;; Check if consent is valid for dataset
(define-read-only (is-consent-valid (participant principal) (consent-type uint) (dataset-id uint))
  (let (
    (consent (map-get? participant-consents 
      { participant: participant, consent-type: consent-type, dataset-id: dataset-id }))
    (current-time (unwrap-panic (get-block-info? time (- block-height u1))))
  )
    (match consent
      consent-data
        (and 
          (get granted consent-data)
          (match (get expires-at consent-data)
            expiry (>= expiry current-time)
            true
          )
        )
      false
    )
  )
)

;; Get total counts
(define-read-only (get-agreement-count)
  (var-get agreement-counter)
)

(define-read-only (get-publication-count)
  (var-get publication-counter)
)

(define-read-only (get-queue-count)
  (var-get queue-counter)
)
