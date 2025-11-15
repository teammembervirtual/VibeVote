;; VibeVote - Decentralized Music Discovery with Token Rewards
;; Listeners earn tokens for early discovery of trending songs
;; Artists pay to promote, listeners earn for accurate predictions

;; Define constants
(define-constant contract-owner tx-sender)
(define-constant err-unauthorized (err u1001))
(define-constant err-insufficient-funds (err u1002))
(define-constant err-song-not-found (err u1003))
(define-constant err-invalid-prediction (err u1004))
(define-constant err-already-predicted (err u1005))
(define-constant err-invalid-amount (err u1006))
(define-constant err-promotion-not-active (err u1007))

;; Token and reward constants
(define-constant token-decimals u1000000)
(define-constant base-discovery-reward u100)
(define-constant base-prediction-reward u50)
(define-constant min-promotion-cost u1000000)
(define-constant max-promotion-cost u100000000)

;; Data structures
;; Song data: { artist, promotion-cost, play-count, trending-score, total-volume }
(define-map songs
  { song-id: uint }
  {
    artist: principal,
    promotion-cost: uint,
    play-count: uint,
    trending-score: uint,
    total-volume: uint,
    created-block: uint,
    active: bool
  }
)

;; Listener balances
(define-map listener-balances
  { listener: principal }
  { balance: uint }
)

;; Early discoverers tracking: { song-id, listener-address } -> discovery-timestamp
(define-map early-discoveries
  { song-id: uint, listener: principal }
  { timestamp: uint, reward-claimed: bool }
)

;; Predictions tracking: { song-id, listener-address } -> { timestamp, prediction-outcome, reward-claimed }
(define-map predictions
  { song-id: uint, listener: principal }
  {
    timestamp: uint,
    prediction-outcome: bool,
    accuracy-score: uint,
    reward-claimed: bool
  }
)

;; Artist promotion balances
(define-map artist-promotions
  { artist: principal, song-id: uint }
  {
    promotion-amount: uint,
    promotion-active: bool,
    promotion-end-block: uint
  }
)

;; Counter for song IDs
(define-data-var song-id-counter uint u0)

;; ============================================================================
;; Write Functions
;; ============================================================================

;; Submit a new song
(define-public (submit-song)
  (let
    (
      (new-song-id (+ (var-get song-id-counter) u1))
    )
    (map-set songs
      { song-id: new-song-id }
      {
        artist: tx-sender,
        promotion-cost: u0,
        play-count: u0,
        trending-score: u0,
        total-volume: u0,
        created-block: block-height,
        active: true
      }
    )
    (var-set song-id-counter new-song-id)
    (ok new-song-id)
  )
)

;; Artist pays to promote a song
(define-public (pay-to-promote (song-id uint) (promotion-amount uint))
  (let
    (
      (song (map-get? songs { song-id: song-id }))
    )
    (asserts! (is-some song) err-song-not-found)
    (asserts! (>= promotion-amount min-promotion-cost) err-invalid-amount)
    (asserts! (<= promotion-amount max-promotion-cost) err-invalid-amount)
    (asserts! (is-eq (get artist (unwrap-panic song)) tx-sender) err-unauthorized)

    ;; Store promotion info
    (map-set artist-promotions
      { artist: tx-sender, song-id: song-id }
      {
        promotion-amount: promotion-amount,
        promotion-active: true,
        promotion-end-block: (+ block-height u1000)
      }
    )

    ;; Update song promotion cost
    (map-set songs
      { song-id: song-id }
      (merge (unwrap-panic song) { promotion-cost: promotion-amount, total-volume: (+ (get total-volume (unwrap-panic song)) promotion-amount) })
    )
    (ok true)
  )
)

;; Listener discovers a song (records early discovery)
(define-public (discover-song (song-id uint))
  (let
    (
      (song (map-get? songs { song-id: song-id }))
      (current-discovery (map-get? early-discoveries { song-id: song-id, listener: tx-sender }))
    )
    (asserts! (is-some song) err-song-not-found)
    (asserts! (get active (unwrap-panic song)) err-song-not-found)
    (asserts! (is-none current-discovery) err-already-predicted)

    ;; Record discovery
    (map-set early-discoveries
      { song-id: song-id, listener: tx-sender }
      { timestamp: block-height, reward-claimed: false }
    )

    ;; Increment play count and trending score
    (map-set songs
      { song-id: song-id }
      (merge (unwrap-panic song) { 
        play-count: (+ (get play-count (unwrap-panic song)) u1),
        trending-score: (+ (get trending-score (unwrap-panic song)) u10)
      })
    )
    (ok true)
  )
)

;; Listener records a prediction about song trending
(define-public (record-prediction (song-id uint) (will-trend bool))
  (let
    (
      (song (map-get? songs { song-id: song-id }))
      (current-prediction (map-get? predictions { song-id: song-id, listener: tx-sender }))
    )
    (asserts! (is-some song) err-song-not-found)
    (asserts! (is-none current-prediction) err-already-predicted)

    ;; Store prediction
    (map-set predictions
      { song-id: song-id, listener: tx-sender }
      {
        timestamp: block-height,
        prediction-outcome: will-trend,
        accuracy-score: u0,
        reward-claimed: false
      }
    )
    (ok true)
  )
)

;; Settle prediction and update accuracy score (contract-owner or oracle)
(define-public (settle-prediction (song-id uint) (listener principal) (actual-trending bool))
  (let
    (
      (prediction (map-get? predictions { song-id: song-id, listener: listener }))
      (song (map-get? songs { song-id: song-id }))
    )
    (asserts! (is-eq tx-sender contract-owner) err-unauthorized)
    (asserts! (is-some prediction) err-invalid-prediction)
    (asserts! (is-some song) err-song-not-found)

    ;; Calculate accuracy: if prediction matches reality, score is 100
    (let
      (
        (accuracy-score (if (is-eq (get prediction-outcome (unwrap-panic prediction)) actual-trending) u100 u0))
      )
      (map-set predictions
        { song-id: song-id, listener: listener }
        (merge (unwrap-panic prediction) { accuracy-score: accuracy-score })
      )
      (ok accuracy-score)
    )
  )
)

;; Listener claims discovery rewards
(define-public (claim-discovery-reward (song-id uint))
  (let
    (
      (discovery (map-get? early-discoveries { song-id: song-id, listener: tx-sender }))
      (song (map-get? songs { song-id: song-id }))
      (listener-balance (default-to { balance: u0 } (map-get? listener-balances { listener: tx-sender })))
      (reward-amount (calculate-discovery-reward song-id tx-sender))
    )
    (asserts! (is-some discovery) err-invalid-prediction)
    (asserts! (is-some song) err-song-not-found)
    (asserts! (not (get reward-claimed (unwrap-panic discovery))) err-invalid-prediction)
    (asserts! (> reward-amount u0) err-invalid-amount)

    ;; Mark reward as claimed
    (map-set early-discoveries
      { song-id: song-id, listener: tx-sender }
      (merge (unwrap-panic discovery) { reward-claimed: true })
    )

    ;; Add reward to listener balance
    (map-set listener-balances
      { listener: tx-sender }
      { balance: (+ (get balance listener-balance) reward-amount) }
    )
    (ok reward-amount)
  )
)

;; Listener claims prediction rewards
(define-public (claim-prediction-reward (song-id uint))
  (let
    (
      (prediction (map-get? predictions { song-id: song-id, listener: tx-sender }))
      (listener-balance (default-to { balance: u0 } (map-get? listener-balances { listener: tx-sender })))
      (accuracy-score (get accuracy-score (unwrap-panic prediction)))
      (reward-amount (/ (* accuracy-score base-prediction-reward) u100))
    )
    (asserts! (is-some prediction) err-invalid-prediction)
    (asserts! (not (get reward-claimed (unwrap-panic prediction))) err-invalid-prediction)
    (asserts! (> accuracy-score u0) err-invalid-prediction)

    ;; Mark reward as claimed
    (map-set predictions
      { song-id: song-id, listener: tx-sender }
      (merge (unwrap-panic prediction) { reward-claimed: true })
    )

    ;; Add reward to listener balance
    (map-set listener-balances
      { listener: tx-sender }
      { balance: (+ (get balance listener-balance) reward-amount) }
    )
    (ok reward-amount)
  )
)

;; ============================================================================
;; Read Functions
;; ============================================================================

;; Calculate discovery reward based on early discovery time
(define-read-only (calculate-discovery-reward (song-id uint) (listener principal))
  (let
    (
      (discovery (map-get? early-discoveries { song-id: song-id, listener: listener }))
      (song (map-get? songs { song-id: song-id }))
    )
    (if (is-none discovery)
      u0
      (if (is-none song)
        u0
        (let
          (
            (time-diff (- block-height (get timestamp (unwrap-panic discovery))))
            (discovery-bonus (if (< time-diff u100) u50 u0))
            (play-bonus (/ (get play-count (unwrap-panic song)) u10))
          )
          (+ base-discovery-reward discovery-bonus play-bonus)
        )
      )
    )
  )
)

;; Get song details
(define-read-only (get-song (song-id uint))
  (map-get? songs { song-id: song-id })
)

;; Get listener balance
(define-read-only (get-listener-balance (listener principal))
  (get balance (default-to { balance: u0 } (map-get? listener-balances { listener: listener })))
)

;; Get listener's discovery for a song
(define-read-only (get-discovery (song-id uint) (listener principal))
  (map-get? early-discoveries { song-id: song-id, listener: listener })
)

;; Get listener's prediction for a song
(define-read-only (get-prediction (song-id uint) (listener principal))
  (map-get? predictions { song-id: song-id, listener: listener })
)

;; Get song trending score
(define-read-only (get-trending-score (song-id uint))
  (let
    (
      (song (map-get? songs { song-id: song-id }))
    )
    (if (is-none song)
      u0
      (get trending-score (unwrap-panic song))
    )
  )
)

;; Get total song discoveries
(define-read-only (get-song-play-count (song-id uint))
  (let
    (
      (song (map-get? songs { song-id: song-id }))
    )
    (if (is-none song)
      u0
      (get play-count (unwrap-panic song))
    )
  )
)

;; Get current song ID counter
(define-read-only (get-next-song-id)
  (+ (var-get song-id-counter) u1)
)
