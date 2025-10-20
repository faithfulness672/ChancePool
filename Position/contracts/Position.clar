;; ChancePool Protocol - Decentralized Probabilistic Distribution System
;; A transparent and verifiable chance-based asset allocation mechanism that enables
;; participants to engage in probabilistic stake distribution across configurable epochs.
;; Features include dynamic stake pricing, multi-recipient allocation, protocol revenue,
;; early withdrawal mechanisms, automated disbursement, and comprehensive analytics.

;; Error Constants
(define-constant ERR-FORBIDDEN-ACTION (err u100))
(define-constant ERR-EPOCH-INACTIVE (err u102))
(define-constant ERR-BALANCE-INSUFFICIENT (err u103))
(define-constant ERR-STAKE-PRICE-INVALID (err u104))
(define-constant ERR-RECIPIENT-COUNT-INVALID (err u105))
(define-constant ERR-STAKES-UNAVAILABLE (err u106))
(define-constant ERR-EARLY-EXIT-EXPIRED (err u107))
(define-constant ERR-EPOCH-IN-PROGRESS (err u108))
(define-constant ERR-RECIPIENTS-FINALIZED (err u109))
(define-constant ERR-EPOCH-DURATION-INVALID (err u110))
(define-constant ERR-EXIT-WINDOW-INVALID (err u111))
(define-constant ERR-RECIPIENT-INDEX-INVALID (err u112))
(define-constant ERR-ALLOCATION-COMPLETED (err u113))
(define-constant ERR-RECIPIENTS-PENDING (err u114))
(define-constant ERR-EPOCH-DATA-MISSING (err u115))

;; Protocol Configuration
(define-constant protocol-coordinator tx-sender)
(define-constant maximum-protocol-fee-basis-points u20)
(define-constant default-stake-price-microstx u1000000)
(define-constant default-protocol-fee-basis-points u5)

;; Epoch State Variables
(define-data-var epoch-active-status bool false)
(define-data-var stake-price-microstx uint default-stake-price-microstx)
(define-data-var accumulated-pool-balance uint u0)
(define-data-var total-stakes-issued uint u0)
(define-data-var allocation-recipient-limit uint u1)
(define-data-var epoch-termination-height uint u0)
(define-data-var early-exit-cutoff-height uint u0)
(define-data-var protocol-fee-basis-points uint default-protocol-fee-basis-points)
(define-data-var per-recipient-allocation-amount uint u0)
(define-data-var recipients-selection-finalized bool false)
(define-data-var allocations-disbursed bool false)
(define-data-var active-epoch-identifier uint u0)
(define-data-var completed-epochs-counter uint u0)

;; Data Storage Maps
(define-map stake-ownership-ledger {stake-id: uint} {stakeholder: principal})
(define-map stakeholder-position-count principal uint)
(define-map allocation-recipients-ledger {recipient-slot: uint} {beneficiary: principal, claimed-status: bool})

;; Historical Analytics Maps
(define-map epoch-chronicle-records 
  {epoch-id: uint} 
  {initiation-height: uint, 
   conclusion-height: uint, 
   stake-unit-price: uint, 
   stakes-distributed: uint, 
   pool-aggregate: uint, 
   beneficiary-count: uint, 
   allocation-per-beneficiary: uint, 
   protocol-revenue: uint,
   finalization-timestamp: uint})

(define-map epoch-beneficiary-chronicle 
  {epoch-id: uint, recipient-slot: uint} 
  {beneficiary: principal, allocation-received: uint})

(define-map stakeholder-aggregate-metrics 
  principal 
  {lifetime-stakes-acquired: uint, 
   lifetime-expenditure: uint, 
   lifetime-distributions: uint, 
   epochs-engaged: uint, 
   epochs-rewarded: uint})

(define-map stakeholder-epoch-engagement 
  {stakeholder: principal, epoch-id: uint} 
  {stakes-acquired: uint, expenditure-total: uint, distributions-received: uint})

;; Authorization Validation
(define-private (verify-coordinator-authority)
  (is-eq tx-sender protocol-coordinator))

;; Epoch State Validation
(define-private (validate-epoch-active)
  (if (var-get epoch-active-status)
    (ok true)
    ERR-EPOCH-INACTIVE))

;; Financial Validation
(define-private (confirm-balance-adequacy (required-microstx uint))
  (if (>= (stx-get-balance tx-sender) required-microstx)
    (ok true)
    ERR-BALANCE-INSUFFICIENT))

;; Recipient Selection Algorithm
(define-private (compute-recipient-stake-index (entropy-seed uint) (iteration-offset uint))
  (mod (+ entropy-seed iteration-offset) (var-get total-stakes-issued)))

;; Distribution Transfer
(define-private (execute-allocation-transfer (recipient principal) (allocation-microstx uint))
  (as-contract (stx-transfer? allocation-microstx tx-sender recipient)))

;; Fee Calculation
(define-private (calculate-protocol-revenue (pool-total uint))
  (/ (* pool-total (var-get protocol-fee-basis-points)) u100))

;; Helper Functions for Analytics Tracking
(define-private (update-stakeholder-metrics-on-acquisition (stakeholder principal) (stake-cost uint) (epoch uint))
  (let ((aggregate-metrics (default-to {lifetime-stakes-acquired: u0, lifetime-expenditure: u0, lifetime-distributions: u0, epochs-engaged: u0, epochs-rewarded: u0} 
                                   (map-get? stakeholder-aggregate-metrics stakeholder)))
        (epoch-metrics (default-to {stakes-acquired: u0, expenditure-total: u0, distributions-received: u0}
                                 (map-get? stakeholder-epoch-engagement {stakeholder: stakeholder, epoch-id: epoch}))))
    (begin
      ;; Update aggregate stakeholder metrics
      (map-set stakeholder-aggregate-metrics stakeholder
        {lifetime-stakes-acquired: (+ (get lifetime-stakes-acquired aggregate-metrics) u1),
         lifetime-expenditure: (+ (get lifetime-expenditure aggregate-metrics) stake-cost),
         lifetime-distributions: (get lifetime-distributions aggregate-metrics),
         epochs-engaged: (if (is-eq (get stakes-acquired epoch-metrics) u0) 
                                (+ (get epochs-engaged aggregate-metrics) u1) 
                                (get epochs-engaged aggregate-metrics)),
         epochs-rewarded: (get epochs-rewarded aggregate-metrics)})
      
      ;; Update epoch-specific engagement
      (map-set stakeholder-epoch-engagement {stakeholder: stakeholder, epoch-id: epoch}
        {stakes-acquired: (+ (get stakes-acquired epoch-metrics) u1),
         expenditure-total: (+ (get expenditure-total epoch-metrics) stake-cost),
         distributions-received: (get distributions-received epoch-metrics)}))))

(define-private (update-stakeholder-metrics-on-distribution (stakeholder principal) (allocation-amount uint))
  (let ((aggregate-metrics (default-to {lifetime-stakes-acquired: u0, lifetime-expenditure: u0, lifetime-distributions: u0, epochs-engaged: u0, epochs-rewarded: u0} 
                                   (map-get? stakeholder-aggregate-metrics stakeholder)))
        (current-epoch (var-get active-epoch-identifier))
        (epoch-metrics (default-to {stakes-acquired: u0, expenditure-total: u0, distributions-received: u0}
                                 (map-get? stakeholder-epoch-engagement {stakeholder: stakeholder, epoch-id: current-epoch}))))
    (begin
      ;; Update aggregate stakeholder metrics
      (map-set stakeholder-aggregate-metrics stakeholder
        {lifetime-stakes-acquired: (get lifetime-stakes-acquired aggregate-metrics),
         lifetime-expenditure: (get lifetime-expenditure aggregate-metrics),
         lifetime-distributions: (+ (get lifetime-distributions aggregate-metrics) allocation-amount),
         epochs-engaged: (get epochs-engaged aggregate-metrics),
         epochs-rewarded: (+ (get epochs-rewarded aggregate-metrics) u1)})
      
      ;; Update epoch-specific engagement
      (map-set stakeholder-epoch-engagement {stakeholder: stakeholder, epoch-id: current-epoch}
        {stakes-acquired: (get stakes-acquired epoch-metrics),
         expenditure-total: (get expenditure-total epoch-metrics),
         distributions-received: (+ (get distributions-received epoch-metrics) allocation-amount)}))))

;; Epoch Initialization
(define-public (initialize-distribution-epoch (duration-blocks uint) (exit-window-blocks uint) (stake-unit-price uint) (recipient-capacity uint) (fee-percentage uint))
  (begin
    (asserts! (verify-coordinator-authority) ERR-FORBIDDEN-ACTION)
    (asserts! (> stake-unit-price u0) ERR-STAKE-PRICE-INVALID)
    (asserts! (> recipient-capacity u0) ERR-RECIPIENT-COUNT-INVALID)
    (asserts! (<= fee-percentage maximum-protocol-fee-basis-points) ERR-FORBIDDEN-ACTION)
    (asserts! (not (var-get epoch-active-status)) ERR-FORBIDDEN-ACTION)
    (asserts! (> duration-blocks u0) ERR-EPOCH-DURATION-INVALID)
    (asserts! (> exit-window-blocks u0) ERR-EXIT-WINDOW-INVALID)
    
    ;; Increment epoch identifier
    (var-set active-epoch-identifier (+ (var-get active-epoch-identifier) u1))
    
    (var-set epoch-active-status true)
    (var-set stake-price-microstx stake-unit-price)
    (var-set accumulated-pool-balance u0)
    (var-set total-stakes-issued u0)
    (var-set allocation-recipient-limit recipient-capacity)
    (var-set epoch-termination-height (+ block-height duration-blocks))
    (var-set early-exit-cutoff-height (+ block-height exit-window-blocks))
    (var-set protocol-fee-basis-points fee-percentage)
    (var-set recipients-selection-finalized false)
    (var-set allocations-disbursed false)
    (ok true)))

;; Stake Acquisition
(define-public (acquire-distribution-stake)
  (let ((unit-cost (var-get stake-price-microstx))
        (current-epoch (var-get active-epoch-identifier)))
    (begin
      (try! (validate-epoch-active))
      (try! (confirm-balance-adequacy unit-cost))
      (try! (stx-transfer? unit-cost tx-sender (as-contract tx-sender)))
      (var-set accumulated-pool-balance (+ (var-get accumulated-pool-balance) unit-cost))
      (var-set total-stakes-issued (+ (var-get total-stakes-issued) u1))
      (map-set stake-ownership-ledger {stake-id: (var-get total-stakes-issued)} {stakeholder: tx-sender})
      (map-set stakeholder-position-count tx-sender (+ (default-to u0 (map-get? stakeholder-position-count tx-sender)) u1))
      
      ;; Update stakeholder analytics
      (update-stakeholder-metrics-on-acquisition tx-sender unit-cost current-epoch)
      
      (ok (var-get total-stakes-issued)))))

;; Stake Redemption (Early Exit)
(define-public (redeem-distribution-stakes (quantity-stakes uint))
  (let ((stakeholder-inventory (default-to u0 (map-get? stakeholder-position-count tx-sender)))
        (redemption-value (* quantity-stakes (var-get stake-price-microstx))))
    (begin
      (try! (validate-epoch-active))
      (asserts! (<= block-height (var-get early-exit-cutoff-height)) ERR-EARLY-EXIT-EXPIRED)
      (asserts! (>= stakeholder-inventory quantity-stakes) ERR-STAKES-UNAVAILABLE)
      (var-set accumulated-pool-balance (- (var-get accumulated-pool-balance) redemption-value))
      (var-set total-stakes-issued (- (var-get total-stakes-issued) quantity-stakes))
      (map-set stakeholder-position-count tx-sender (- stakeholder-inventory quantity-stakes))
      (as-contract (stx-transfer? redemption-value tx-sender tx-sender)))))

;; Epoch Finalization
(define-public (finalize-distribution-epoch)
  (let ((total-pool (var-get accumulated-pool-balance))
        (recipient-capacity (var-get allocation-recipient-limit))
        (stakes-in-circulation (var-get total-stakes-issued))
        (protocol-revenue (calculate-protocol-revenue total-pool))
        (current-epoch (var-get active-epoch-identifier))
        (epoch-start-height (- (var-get epoch-termination-height) u144))) ;; Approximate start block
    (begin
      (asserts! (verify-coordinator-authority) ERR-FORBIDDEN-ACTION)
      (asserts! (>= block-height (var-get epoch-termination-height)) ERR-EPOCH-IN-PROGRESS)
      (try! (validate-epoch-active))
      (asserts! (> stakes-in-circulation u0) ERR-RECIPIENT-COUNT-INVALID)
      (var-set epoch-active-status false)
      (try! (as-contract (stx-transfer? protocol-revenue tx-sender protocol-coordinator)))
      (let ((distributable-pool (- total-pool protocol-revenue)))
        (var-set per-recipient-allocation-amount (/ distributable-pool recipient-capacity)))
      
      ;; Record epoch chronicle
      (map-set epoch-chronicle-records 
        {epoch-id: current-epoch}
        {initiation-height: epoch-start-height,
         conclusion-height: (var-get epoch-termination-height),
         stake-unit-price: (var-get stake-price-microstx),
         stakes-distributed: stakes-in-circulation,
         pool-aggregate: total-pool,
         beneficiary-count: recipient-capacity,
         allocation-per-beneficiary: (var-get per-recipient-allocation-amount),
         protocol-revenue: protocol-revenue,
         finalization-timestamp: block-height})
      
      (var-set completed-epochs-counter (+ (var-get completed-epochs-counter) u1))
      (ok true))))

;; Recipient Determination
(define-public (determine-allocation-recipients (entropy-source uint))
  (let ((recipient-capacity (var-get allocation-recipient-limit))
        (available-stakes (var-get total-stakes-issued)))
    (begin
      (asserts! (verify-coordinator-authority) ERR-FORBIDDEN-ACTION)
      (asserts! (not (var-get epoch-active-status)) ERR-EPOCH-INACTIVE)
      (asserts! (not (var-get recipients-selection-finalized)) ERR-RECIPIENTS-FINALIZED)
      (asserts! (> available-stakes u0) ERR-RECIPIENT-COUNT-INVALID)
      (var-set recipients-selection-finalized true)
      (let ((selection-outcome (fold process-recipient-selection
                                           (list u0 u1 u2 u3 u4 u5 u6 u7 u8 u9)
                                           {entropy-value: entropy-source, slot-index: u0, remaining-slots: recipient-capacity})))
        (ok (get slot-index selection-outcome))))))

;; Recipient Selection Processing
(define-private (process-recipient-selection (iteration uint) (selection-state {entropy-value: uint, slot-index: uint, remaining-slots: uint}))
  (if (> (get remaining-slots selection-state) u0)
    (let ((selected-stake-index (compute-recipient-stake-index (get entropy-value selection-state) iteration))
          (beneficiary-principal (get stakeholder (unwrap-panic (map-get? stake-ownership-ledger {stake-id: (+ selected-stake-index u1)})))))
      (begin
        (map-set allocation-recipients-ledger {recipient-slot: (get slot-index selection-state)} {beneficiary: beneficiary-principal, claimed-status: false})
        
        ;; Record beneficiary in chronicle
        (map-set epoch-beneficiary-chronicle 
          {epoch-id: (var-get active-epoch-identifier), recipient-slot: (get slot-index selection-state)}
          {beneficiary: beneficiary-principal, allocation-received: (var-get per-recipient-allocation-amount)})
        
        {entropy-value: (+ (get entropy-value selection-state) u1),
         slot-index: (+ (get slot-index selection-state) u1),
         remaining-slots: (- (get remaining-slots selection-state) u1)}))
    selection-state))

;; Automated Allocation Distribution
(define-public (disburse-all-allocations)
  (let ((recipient-capacity (var-get allocation-recipient-limit))
        (allocation-per-beneficiary (var-get per-recipient-allocation-amount)))
    (begin
      (asserts! (verify-coordinator-authority) ERR-FORBIDDEN-ACTION)
      (asserts! (var-get recipients-selection-finalized) ERR-RECIPIENTS-PENDING)
      (asserts! (not (var-get allocations-disbursed)) ERR-ALLOCATION-COMPLETED)
      (asserts! (> allocation-per-beneficiary u0) ERR-RECIPIENT-COUNT-INVALID)
      (let ((disbursement-outcome (fold disburse-single-allocation
                                       (list u0 u1 u2 u3 u4 u5 u6 u7 u8 u9)
                                       {slot-index: u0, total-recipients: recipient-capacity, allocation-amount: allocation-per-beneficiary, success-tally: u0})))
        (var-set allocations-disbursed true)
        (ok (get success-tally disbursement-outcome))))))

;; Single Allocation Disbursement Helper
(define-private (disburse-single-allocation (iteration uint) (disbursement-state {slot-index: uint, total-recipients: uint, allocation-amount: uint, success-tally: uint}))
  (if (< (get slot-index disbursement-state) (get total-recipients disbursement-state))
    (let ((recipient-record-opt (map-get? allocation-recipients-ledger {recipient-slot: (get slot-index disbursement-state)})))
      (match recipient-record-opt
        recipient-record
        (let ((beneficiary (get beneficiary recipient-record))
              (previously-claimed (get claimed-status recipient-record)))
          (if (not previously-claimed)
            (match (as-contract (stx-transfer? (get allocation-amount disbursement-state) tx-sender beneficiary))
              success
              (begin
                (map-set allocation-recipients-ledger 
                  {recipient-slot: (get slot-index disbursement-state)} 
                  {beneficiary: beneficiary, claimed-status: true})
                (update-stakeholder-metrics-on-distribution beneficiary (get allocation-amount disbursement-state))
                {slot-index: (+ (get slot-index disbursement-state) u1),
                 total-recipients: (get total-recipients disbursement-state),
                 allocation-amount: (get allocation-amount disbursement-state),
                 success-tally: (+ (get success-tally disbursement-state) u1)})
              error-response
              {slot-index: (+ (get slot-index disbursement-state) u1),
               total-recipients: (get total-recipients disbursement-state),
               allocation-amount: (get allocation-amount disbursement-state),
               success-tally: (get success-tally disbursement-state)})
            {slot-index: (+ (get slot-index disbursement-state) u1),
             total-recipients: (get total-recipients disbursement-state),
             allocation-amount: (get allocation-amount disbursement-state),
             success-tally: (get success-tally disbursement-state)}))
        {slot-index: (+ (get slot-index disbursement-state) u1),
         total-recipients: (get total-recipients disbursement-state),
         allocation-amount: (get allocation-amount disbursement-state),
         success-tally: (get success-tally disbursement-state)}))
    disbursement-state))

;; Individual Allocation Claim
(define-public (claim-allocation-distribution (recipient-slot uint))
  (let ((recipient-record (unwrap! (map-get? allocation-recipients-ledger {recipient-slot: recipient-slot}) ERR-RECIPIENT-INDEX-INVALID))
        (registered-beneficiary (get beneficiary recipient-record))
        (previously-claimed (get claimed-status recipient-record))
        (allocation-amount (var-get per-recipient-allocation-amount)))
    (begin
      (asserts! (is-eq tx-sender registered-beneficiary) ERR-FORBIDDEN-ACTION)
      (asserts! (not previously-claimed) ERR-FORBIDDEN-ACTION)
      (asserts! (not (var-get allocations-disbursed)) ERR-ALLOCATION-COMPLETED)
      (try! (execute-allocation-transfer registered-beneficiary allocation-amount))
      (asserts! (< recipient-slot (var-get allocation-recipient-limit)) ERR-RECIPIENT-INDEX-INVALID)
      (map-set allocation-recipients-ledger {recipient-slot: recipient-slot} {beneficiary: registered-beneficiary, claimed-status: true})
      
      ;; Update stakeholder metrics with distribution
      (update-stakeholder-metrics-on-distribution registered-beneficiary allocation-amount)
      
      (ok true))))

;; Query Functions
(define-read-only (get-stake-price)
  (ok (var-get stake-price-microstx)))

(define-read-only (get-pool-balance)
  (ok (var-get accumulated-pool-balance)))

(define-read-only (get-stakeholder-position-count (stakeholder principal))
  (ok (default-to u0 (map-get? stakeholder-position-count stakeholder))))

(define-read-only (get-total-stakes-issued)
  (ok (var-get total-stakes-issued)))

(define-read-only (is-epoch-active)
  (ok (var-get epoch-active-status)))

(define-read-only (get-epoch-termination-height)
  (ok (var-get epoch-termination-height)))

(define-read-only (get-early-exit-cutoff)
  (ok (var-get early-exit-cutoff-height)))

(define-read-only (get-protocol-fee-rate)
  (ok (var-get protocol-fee-basis-points)))

(define-read-only (get-recipient-details (recipient-slot uint))
  (ok (map-get? allocation-recipients-ledger {recipient-slot: recipient-slot})))

(define-read-only (check-recipients-finalized)
  (ok (var-get recipients-selection-finalized)))

(define-read-only (check-allocations-disbursed)
  (ok (var-get allocations-disbursed)))

;; Analytics Query Functions
(define-read-only (get-active-epoch-id)
  (ok (var-get active-epoch-identifier)))

(define-read-only (get-completed-epochs-count)
  (ok (var-get completed-epochs-counter)))

(define-read-only (get-epoch-chronicle (epoch-id uint))
  (ok (map-get? epoch-chronicle-records {epoch-id: epoch-id})))

(define-read-only (get-epoch-beneficiary (epoch-id uint) (recipient-slot uint))
  (ok (map-get? epoch-beneficiary-chronicle {epoch-id: epoch-id, recipient-slot: recipient-slot})))

(define-read-only (get-stakeholder-aggregate-stats (stakeholder principal))
  (ok (map-get? stakeholder-aggregate-metrics stakeholder)))

(define-read-only (get-stakeholder-epoch-stats (stakeholder principal) (epoch-id uint))
  (ok (map-get? stakeholder-epoch-engagement {stakeholder: stakeholder, epoch-id: epoch-id})))

(define-read-only (calculate-stakeholder-efficiency-ratio (stakeholder principal))
  (let ((metrics (map-get? stakeholder-aggregate-metrics stakeholder)))
    (match metrics
      stakeholder-data
      (let ((total-expended (get lifetime-expenditure stakeholder-data))
            (total-received (get lifetime-distributions stakeholder-data)))
        (if (> total-expended u0)
          (ok (some (/ (* total-received u100) total-expended)))
          (ok none)))
      (ok none))))