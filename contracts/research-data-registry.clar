;; Medical Research Data Registry Contract
;; Manages research data registration, standardization, and quality assurance

;; Define error codes
(define-constant ERR_UNAUTHORIZED (err u101))
(define-constant ERR_NOT_FOUND (err u102))
(define-constant ERR_INVALID_STATUS (err u103))
(define-constant ERR_INVALID_STANDARD (err u104))
(define-constant ERR_ALREADY_EXISTS (err u105))
(define-constant ERR_INVALID_REVIEWER (err u106))
(define-constant ERR_DATASET_LOCKED (err u107))

;; Define contract owner
(define-constant CONTRACT_OWNER tx-sender)

;; Define data standards
(define-constant STANDARD_CDISC_SDTM u1)
(define-constant STANDARD_CDISC_ADAM u2)
(define-constant STANDARD_FHIR_GENOMICS u3)
(define-constant STANDARD_DICOM u4)
(define-constant STANDARD_HL7_FHIR u5)

;; Define dataset status codes
(define-constant STATUS_DRAFT u1)
(define-constant STATUS_SUBMITTED u2)
(define-constant STATUS_UNDER_REVIEW u3)
(define-constant STATUS_APPROVED u4)
(define-constant STATUS_REJECTED u5)
(define-constant STATUS_CERTIFIED u6)

;; Dataset structure
(define-map datasets
  { dataset-id: uint }
  {
    title: (string-ascii 256),
    description: (string-ascii 1024),
    researcher: principal,
    institution: (string-ascii 128),
    data-standard: uint,
    status: uint,
    created-at: uint,
    updated-at: uint,
    consent-hash: (buff 32),
    data-hash: (buff 32),
    privacy-level: uint,
    participant-count: uint,
    reviewer: (optional principal),
    review-notes: (optional (string-ascii 512)),
    certification-date: (optional uint)
  }
)

;; Quality validation results
(define-map validation-results
  { dataset-id: uint }
  {
    completeness-score: uint,
    accuracy-score: uint,
    consistency-score: uint,
    standards-compliance: bool,
    validation-date: uint,
    validator: principal,
    issues: (list 10 (string-ascii 256))
  }
)

;; Approved reviewers
(define-map authorized-reviewers
  { reviewer: principal }
  {
    name: (string-ascii 128),
    institution: (string-ascii 128),
    specialization: (string-ascii 256),
    approved-at: uint,
    approved-by: principal
  }
)

;; Dataset counter
(define-data-var dataset-counter uint u0)

;; Standard compliance requirements
(define-map standard-requirements
  { standard-id: uint }
  {
    name: (string-ascii 64),
    description: (string-ascii 256),
    required-fields: (list 20 (string-ascii 64)),
    validation-rules: (string-ascii 512)
  }
)

;; Initialize standard requirements
(map-set standard-requirements 
  { standard-id: STANDARD_CDISC_SDTM }
  {
    name: "CDISC SDTM",
    description: "Clinical Data Interchange Standards Consortium Study Data Tabulation Model",
    required-fields: (list "STUDYID" "DOMAIN" "USUBJID" "SUBJID" "VISITNUM"),
    validation-rules: "Must include study identifier, domain, unique subject identifier"
  }
)

(map-set standard-requirements 
  { standard-id: STANDARD_FHIR_GENOMICS }
  {
    name: "FHIR Genomics",
    description: "Fast Healthcare Interoperability Resources for Genomic Data",
    required-fields: (list "Patient" "Specimen" "DiagnosticReport" "Observation" "Sequence"),
    validation-rules: "Must conform to FHIR R4 genomics profile specifications"
  }
)

;; Event helper functions
(define-private (emit-dataset-registered (dataset-id uint) (researcher principal))
  (print { event: "dataset-registered", dataset-id: dataset-id, researcher: researcher })
)

(define-private (emit-dataset-submitted-for-review (dataset-id uint) (reviewer principal))
  (print { event: "dataset-submitted", dataset-id: dataset-id, reviewer: reviewer })
)

;; Register a new dataset
(define-public (register-dataset 
    (title (string-ascii 256))
    (description (string-ascii 1024))
    (institution (string-ascii 128))
    (data-standard uint)
    (consent-hash (buff 32))
    (data-hash (buff 32))
    (privacy-level uint)
    (participant-count uint)
  )
  (let (
    (new-id (+ (var-get dataset-counter) u1))
    (current-time (unwrap-panic (get-block-info? time (- block-height u1))))
  )
    ;; Validate data standard
    (asserts! (or (is-eq data-standard STANDARD_CDISC_SDTM)
                  (is-eq data-standard STANDARD_CDISC_ADAM)
                  (is-eq data-standard STANDARD_FHIR_GENOMICS)
                  (is-eq data-standard STANDARD_DICOM)
                  (is-eq data-standard STANDARD_HL7_FHIR)) ERR_INVALID_STANDARD)
    
    ;; Create dataset entry
    (map-set datasets
      { dataset-id: new-id }
      {
        title: title,
        description: description,
        researcher: tx-sender,
        institution: institution,
        data-standard: data-standard,
        status: STATUS_DRAFT,
        created-at: current-time,
        updated-at: current-time,
        consent-hash: consent-hash,
        data-hash: data-hash,
        privacy-level: privacy-level,
        participant-count: participant-count,
        reviewer: none,
        review-notes: none,
        certification-date: none
      }
    )
    
    ;; Update counter
    (var-set dataset-counter new-id)
    
    ;; Emit event
    (emit-dataset-registered new-id tx-sender)
    
    (ok new-id)
  )
)

;; Update dataset metadata (only by original researcher)
(define-public (update-dataset
    (dataset-id uint)
    (title (string-ascii 256))
    (description (string-ascii 1024))
    (institution (string-ascii 128))
  )
  (let (
    (dataset (unwrap! (map-get? datasets { dataset-id: dataset-id }) ERR_NOT_FOUND))
    (current-time (unwrap-panic (get-block-info? time (- block-height u1))))
  )
    ;; Check authorization
    (asserts! (is-eq tx-sender (get researcher dataset)) ERR_UNAUTHORIZED)
    
    ;; Check if dataset is not locked (approved/certified)
    (asserts! (not (or (is-eq (get status dataset) STATUS_APPROVED)
                       (is-eq (get status dataset) STATUS_CERTIFIED))) ERR_DATASET_LOCKED)
    
    ;; Update dataset
    (map-set datasets
      { dataset-id: dataset-id }
      (merge dataset {
        title: title,
        description: description,
        institution: institution,
        updated-at: current-time
      })
    )
    
    (ok true)
  )
)

;; Add authorized reviewer (only contract owner)
(define-public (add-reviewer
    (reviewer principal)
    (name (string-ascii 128))
    (institution (string-ascii 128))
    (specialization (string-ascii 256))
  )
  (let (
    (current-time (unwrap-panic (get-block-info? time (- block-height u1))))
  )
    ;; Check authorization
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    
    ;; Add reviewer
    (map-set authorized-reviewers
      { reviewer: reviewer }
      {
        name: name,
        institution: institution,
        specialization: specialization,
        approved-at: current-time,
        approved-by: tx-sender
      }
    )
    
    (ok true)
  )
)

;; Submit dataset for quality review
(define-public (submit-for-review (dataset-id uint))
  (let (
    (dataset (unwrap! (map-get? datasets { dataset-id: dataset-id }) ERR_NOT_FOUND))
    (current-time (unwrap-panic (get-block-info? time (- block-height u1))))
  )
    ;; Check authorization
    (asserts! (is-eq tx-sender (get researcher dataset)) ERR_UNAUTHORIZED)
    
    ;; Check current status
    (asserts! (is-eq (get status dataset) STATUS_DRAFT) ERR_INVALID_STATUS)
    
    ;; Update status
    (map-set datasets
      { dataset-id: dataset-id }
      (merge dataset {
        status: STATUS_SUBMITTED,
        updated-at: current-time
      })
    )
    
    (ok true)
  )
)

;; Assign reviewer to dataset (only authorized reviewers)
(define-public (assign-reviewer (dataset-id uint) (reviewer principal))
  (let (
    (dataset (unwrap! (map-get? datasets { dataset-id: dataset-id }) ERR_NOT_FOUND))
    (current-time (unwrap-panic (get-block-info? time (- block-height u1))))
  )
    ;; Check if reviewer is authorized
    (asserts! (is-some (map-get? authorized-reviewers { reviewer: reviewer })) ERR_INVALID_REVIEWER)
    
    ;; Check if dataset is submitted
    (asserts! (is-eq (get status dataset) STATUS_SUBMITTED) ERR_INVALID_STATUS)
    
    ;; Assign reviewer and update status
    (map-set datasets
      { dataset-id: dataset-id }
      (merge dataset {
        status: STATUS_UNDER_REVIEW,
        reviewer: (some reviewer),
        updated-at: current-time
      })
    )
    
    ;; Emit event
    (emit-dataset-submitted-for-review dataset-id reviewer)
    
    (ok true)
  )
)

;; Validate dataset quality (only assigned reviewer)
(define-public (validate-dataset
    (dataset-id uint)
    (completeness-score uint)
    (accuracy-score uint)
    (consistency-score uint)
    (standards-compliance bool)
    (issues (list 10 (string-ascii 256)))
  )
  (let (
    (dataset (unwrap! (map-get? datasets { dataset-id: dataset-id }) ERR_NOT_FOUND))
    (current-time (unwrap-panic (get-block-info? time (- block-height u1))))
  )
    ;; Check authorization (must be assigned reviewer)
    (asserts! (is-eq (some tx-sender) (get reviewer dataset)) ERR_UNAUTHORIZED)
    
    ;; Check status
    (asserts! (is-eq (get status dataset) STATUS_UNDER_REVIEW) ERR_INVALID_STATUS)
    
    ;; Validate scores (0-100)
    (asserts! (<= completeness-score u100) ERR_INVALID_STATUS)
    (asserts! (<= accuracy-score u100) ERR_INVALID_STATUS)
    (asserts! (<= consistency-score u100) ERR_INVALID_STATUS)
    
    ;; Record validation results
    (map-set validation-results
      { dataset-id: dataset-id }
      {
        completeness-score: completeness-score,
        accuracy-score: accuracy-score,
        consistency-score: consistency-score,
        standards-compliance: standards-compliance,
        validation-date: current-time,
        validator: tx-sender,
        issues: issues
      }
    )
    
    (ok true)
  )
)

;; Approve or reject dataset after validation
(define-public (review-dataset
    (dataset-id uint)
    (approved bool)
    (review-notes (string-ascii 512))
  )
  (let (
    (dataset (unwrap! (map-get? datasets { dataset-id: dataset-id }) ERR_NOT_FOUND))
    (validation (map-get? validation-results { dataset-id: dataset-id }))
    (current-time (unwrap-panic (get-block-info? time (- block-height u1))))
    (new-status (if approved STATUS_APPROVED STATUS_REJECTED))
  )
    ;; Check authorization (must be assigned reviewer)
    (asserts! (is-eq (some tx-sender) (get reviewer dataset)) ERR_UNAUTHORIZED)
    
    ;; Check status
    (asserts! (is-eq (get status dataset) STATUS_UNDER_REVIEW) ERR_INVALID_STATUS)
    
    ;; Validation must be completed first
    (asserts! (is-some validation) ERR_INVALID_STATUS)
    
    ;; Update dataset status
    (map-set datasets
      { dataset-id: dataset-id }
      (merge dataset {
        status: new-status,
        review-notes: (some review-notes),
        updated-at: current-time
      })
    )
    
    (ok approved)
  )
)

;; Certify approved dataset (final step)
(define-public (certify-dataset (dataset-id uint))
  (let (
    (dataset (unwrap! (map-get? datasets { dataset-id: dataset-id }) ERR_NOT_FOUND))
    (current-time (unwrap-panic (get-block-info? time (- block-height u1))))
  )
    ;; Check if reviewer is authorized
    (asserts! (is-some (map-get? authorized-reviewers { reviewer: tx-sender })) ERR_INVALID_REVIEWER)
    
    ;; Check status (must be approved)
    (asserts! (is-eq (get status dataset) STATUS_APPROVED) ERR_INVALID_STATUS)
    
    ;; Certify dataset
    (map-set datasets
      { dataset-id: dataset-id }
      (merge dataset {
        status: STATUS_CERTIFIED,
        certification-date: (some current-time),
        updated-at: current-time
      })
    )
    
    (ok true)
  )
)

;; Get dataset information
(define-read-only (get-dataset (dataset-id uint))
  (map-get? datasets { dataset-id: dataset-id })
)

;; Get validation results
(define-read-only (get-validation-results (dataset-id uint))
  (map-get? validation-results { dataset-id: dataset-id })
)

;; Get reviewer information
(define-read-only (get-reviewer-info (reviewer principal))
  (map-get? authorized-reviewers { reviewer: reviewer })
)

;; Get standard requirements
(define-read-only (get-standard-requirements (standard-id uint))
  (map-get? standard-requirements { standard-id: standard-id })
)

;; Get total dataset count
(define-read-only (get-dataset-count)
  (var-get dataset-counter)
)

;; Check if dataset belongs to researcher
(define-read-only (is-researcher-dataset (dataset-id uint) (researcher principal))
  (let (
    (dataset (map-get? datasets { dataset-id: dataset-id }))
  )
    (match dataset
      data (is-eq researcher (get researcher data))
      false
    )
  )
)

;; Check dataset status
(define-read-only (get-dataset-status (dataset-id uint))
  (let (
    (dataset (map-get? datasets { dataset-id: dataset-id }))
  )
    (match dataset
      data (get status data)
      u0
    )
  )
)

;; Check if dataset meets quality thresholds
(define-read-only (check-quality-threshold (dataset-id uint))
  (let (
    (validation (map-get? validation-results { dataset-id: dataset-id }))
  )
    (match validation
      result
        (and 
          (>= (get completeness-score result) u80)
          (>= (get accuracy-score result) u85)
          (>= (get consistency-score result) u75)
          (get standards-compliance result)
        )
      false
    )
  )
)

;; Update privacy level (researcher only)
(define-public (update-privacy-level (dataset-id uint) (new-privacy-level uint))
  (let (
    (dataset (unwrap! (map-get? datasets { dataset-id: dataset-id }) ERR_NOT_FOUND))
    (current-time (unwrap-panic (get-block-info? time (- block-height u1))))
  )
    ;; Check authorization
    (asserts! (is-eq tx-sender (get researcher dataset)) ERR_UNAUTHORIZED)
    
    ;; Check if dataset is not certified (can't change certified datasets)
    (asserts! (not (is-eq (get status dataset) STATUS_CERTIFIED)) ERR_DATASET_LOCKED)
    
    ;; Validate privacy level (1-5 scale)
    (asserts! (and (>= new-privacy-level u1) (<= new-privacy-level u5)) ERR_INVALID_STATUS)
    
    ;; Update privacy level
    (map-set datasets
      { dataset-id: dataset-id }
      (merge dataset {
        privacy-level: new-privacy-level,
        updated-at: current-time
      })
    )
    
    (ok true)
  )
)

;; Update consent hash (researcher only)
(define-public (update-consent-hash (dataset-id uint) (new-consent-hash (buff 32)))
  (let (
    (dataset (unwrap! (map-get? datasets { dataset-id: dataset-id }) ERR_NOT_FOUND))
    (current-time (unwrap-panic (get-block-info? time (- block-height u1))))
  )
    ;; Check authorization
    (asserts! (is-eq tx-sender (get researcher dataset)) ERR_UNAUTHORIZED)
    
    ;; Update consent hash
    (map-set datasets
      { dataset-id: dataset-id }
      (merge dataset {
        consent-hash: new-consent-hash,
        updated-at: current-time
      })
    )
    
    (ok true)
  )
)

;; Check if specific dataset is pending review
(define-read-only (is-dataset-pending-review (dataset-id uint))
  (is-eq (get-dataset-status dataset-id) STATUS_SUBMITTED)
)

;; Check if dataset is assigned to specific reviewer
(define-read-only (is-dataset-assigned-to-reviewer (dataset-id uint) (reviewer principal))
  (let (
    (dataset (map-get? datasets { dataset-id: dataset-id }))
  )
    (match dataset
      data
        (and 
          (is-eq (get status data) STATUS_UNDER_REVIEW)
          (is-eq (some reviewer) (get reviewer data))
        )
      false
    )
  )
)

;; Emergency functions for contract owner
(define-public (emergency-pause-dataset (dataset-id uint))
  (let (
    (dataset (unwrap! (map-get? datasets { dataset-id: dataset-id }) ERR_NOT_FOUND))
    (current-time (unwrap-panic (get-block-info? time (- block-height u1))))
  )
    ;; Only contract owner
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    
    ;; Set to draft status (effectively pausing)
    (map-set datasets
      { dataset-id: dataset-id }
      (merge dataset {
        status: STATUS_DRAFT,
        reviewer: none,
        updated-at: current-time
      })
    )
    
    (ok true)
  )
)
