;; Conversational Practice Engine Contract
;; Conducts natural conversations in target language with contextual responses
;; Provides pronunciation correction and grammar feedback

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-already-exists (err u202))
(define-constant err-invalid-input (err u203))
(define-constant err-unauthorized (err u204))
(define-constant err-session-closed (err u205))

;; Proficiency levels for conversation difficulty
(define-constant level-beginner u1)
(define-constant level-intermediate u2)
(define-constant level-advanced u3)
(define-constant level-native u4)

;; Conversation scenario types
(define-constant scenario-casual u1)
(define-constant scenario-business u2)
(define-constant scenario-travel u3)
(define-constant scenario-academic u4)
(define-constant scenario-restaurant u5)
(define-constant scenario-shopping u6)

;; Feedback types
(define-constant feedback-pronunciation u1)
(define-constant feedback-grammar u2)
(define-constant feedback-vocabulary u3)
(define-constant feedback-fluency u4)

;; Data Variables
(define-data-var total-sessions uint u0)
(define-data-var total-corrections uint u0)
(define-data-var total-participants uint u0)

;; Data Maps
;; Practice session records
(define-map practice-sessions
  uint
  {
    student: principal,
    scenario-type: uint,
    difficulty-level: uint,
    started-at: uint,
    ended-at: uint,
    turns-completed: uint,
    active: bool
  }
)

;; Conversation turns in each session
(define-map conversation-turns
  { session-id: uint, turn-number: uint }
  {
    speaker: principal,
    message: (string-utf8 500),
    timestamp: uint,
    response-time: uint
  }
)

;; Pronunciation feedback records
(define-map pronunciation-corrections
  { session-id: uint, turn-number: uint }
  {
    original-text: (string-utf8 200),
    phonetic-issues: (list 10 (string-ascii 50)),
    accuracy-score: uint,
    suggestions: (string-utf8 300),
    corrected-at: uint
  }
)

;; Grammar corrections
(define-map grammar-corrections
  { session-id: uint, turn-number: uint }
  {
    original-text: (string-utf8 200),
    mistakes: (list 10 (string-ascii 100)),
    corrected-text: (string-utf8 200),
    explanation: (string-utf8 300),
    corrected-at: uint
  }
)

;; Student conversation progress
(define-map conversation-progress
  principal
  {
    total-sessions: uint,
    total-turns: uint,
    pronunciation-score: uint,
    grammar-score: uint,
    fluency-score: uint,
    vocabulary-score: uint,
    last-session: uint
  }
)

;; Scenario completion tracking
(define-map scenario-completions
  { student: principal, scenario: uint }
  {
    completed-count: uint,
    best-score: uint,
    average-score: uint,
    last-attempt: uint
  }
)

;; Role-playing achievements
(define-map role-play-achievements
  { student: principal, scenario: uint, level: uint }
  {
    completed: bool,
    score: uint,
    completion-time: uint,
    attempts: uint
  }
)

;; Vocabulary usage tracking
(define-map vocabulary-usage
  { student: principal, word: (string-utf8 50) }
  {
    usage-count: uint,
    first-used: uint,
    last-used: uint,
    context-appropriate: bool
  }
)

;; Feedback preferences
(define-map feedback-settings
  principal
  {
    immediate-correction: bool,
    native-language-explanations: bool,
    detailed-feedback: bool,
    pronunciation-focus: bool
  }
)

;; Read-only functions
(define-read-only (get-practice-session (session-id uint))
  (ok (map-get? practice-sessions session-id))
)

(define-read-only (get-conversation-turn (session-id uint) (turn-number uint))
  (ok (map-get? conversation-turns { session-id: session-id, turn-number: turn-number }))
)

(define-read-only (get-pronunciation-correction (session-id uint) (turn-number uint))
  (ok (map-get? pronunciation-corrections { session-id: session-id, turn-number: turn-number }))
)

(define-read-only (get-grammar-correction (session-id uint) (turn-number uint))
  (ok (map-get? grammar-corrections { session-id: session-id, turn-number: turn-number }))
)

(define-read-only (get-conversation-progress (student principal))
  (ok (map-get? conversation-progress student))
)

(define-read-only (get-scenario-completion (student principal) (scenario uint))
  (ok (map-get? scenario-completions { student: student, scenario: scenario }))
)

(define-read-only (get-role-play-achievement (student principal) (scenario uint) (level uint))
  (ok (map-get? role-play-achievements { student: student, scenario: scenario, level: level }))
)

(define-read-only (get-feedback-settings (student principal))
  (ok (map-get? feedback-settings student))
)

(define-read-only (get-total-sessions)
  (ok (var-get total-sessions))
)

(define-read-only (get-total-corrections)
  (ok (var-get total-corrections))
)

;; Public functions
;; Start a new practice session
(define-public (start-practice-session
  (scenario-type uint)
  (difficulty-level uint))
  (let
    (
      (session-id (var-get total-sessions))
      (student tx-sender)
    )
    (asserts! (and (>= scenario-type scenario-casual) (<= scenario-type scenario-shopping)) err-invalid-input)
    (asserts! (and (>= difficulty-level level-beginner) (<= difficulty-level level-native)) err-invalid-input)
    
    (map-set practice-sessions session-id {
      student: student,
      scenario-type: scenario-type,
      difficulty-level: difficulty-level,
      started-at: stacks-block-height,
      ended-at: u0,
      turns-completed: u0,
      active: true
    })
    
    (var-set total-sessions (+ session-id u1))
    (unwrap-panic (initialize-progress student))
    (ok session-id)
  )
)

;; Initialize or update student progress
(define-private (initialize-progress (student principal))
  (let
    (
      (existing (map-get? conversation-progress student))
    )
    (if (is-none existing)
      (map-set conversation-progress student {
        total-sessions: u1,
        total-turns: u0,
        pronunciation-score: u0,
        grammar-score: u0,
        fluency-score: u0,
        vocabulary-score: u0,
        last-session: stacks-block-height
      })
      (map-set conversation-progress student
        (merge (unwrap-panic existing) 
          { total-sessions: (+ (get total-sessions (unwrap-panic existing)) u1),
            last-session: stacks-block-height })
      )
    )
    (ok true)
  )
)

;; Add a conversation turn
(define-public (add-conversation-turn
  (session-id uint)
  (message (string-utf8 500))
  (response-time uint))
  (let
    (
      (session (unwrap! (map-get? practice-sessions session-id) err-not-found))
      (turn-number (get turns-completed session))
    )
    (asserts! (get active session) err-session-closed)
    (asserts! (is-eq (get student session) tx-sender) err-unauthorized)
    
    (map-set conversation-turns { session-id: session-id, turn-number: turn-number } {
      speaker: tx-sender,
      message: message,
      timestamp: stacks-block-height,
      response-time: response-time
    })
    
    (map-set practice-sessions session-id
      (merge session { turns-completed: (+ turn-number u1) })
    )
    
    (update-turn-count tx-sender)
  )
)

;; Update turn count in progress
(define-private (update-turn-count (student principal))
  (let
    (
      (progress (unwrap! (map-get? conversation-progress student) err-not-found))
    )
    (map-set conversation-progress student
      (merge progress { total-turns: (+ (get total-turns progress) u1) })
    )
    (ok true)
  )
)

;; Add pronunciation correction
(define-public (add-pronunciation-correction
  (session-id uint)
  (turn-number uint)
  (original-text (string-utf8 200))
  (phonetic-issues (list 10 (string-ascii 50)))
  (accuracy-score uint)
  (suggestions (string-utf8 300)))
  (let
    (
      (session (unwrap! (map-get? practice-sessions session-id) err-not-found))
    )
    (asserts! (<= accuracy-score u100) err-invalid-input)
    
    (map-set pronunciation-corrections { session-id: session-id, turn-number: turn-number } {
      original-text: original-text,
      phonetic-issues: phonetic-issues,
      accuracy-score: accuracy-score,
      suggestions: suggestions,
      corrected-at: stacks-block-height
    })
    
    (var-set total-corrections (+ (var-get total-corrections) u1))
    (update-pronunciation-score (get student session) accuracy-score)
  )
)

;; Update pronunciation score in progress
(define-private (update-pronunciation-score (student principal) (score uint))
  (let
    (
      (progress (unwrap! (map-get? conversation-progress student) err-not-found))
      (current-score (get pronunciation-score progress))
      (sessions (get total-sessions progress))
      (new-score (/ (+ (* current-score sessions) score) (+ sessions u1)))
    )
    (map-set conversation-progress student
      (merge progress { pronunciation-score: new-score })
    )
    (ok true)
  )
)

;; Add grammar correction
(define-public (add-grammar-correction
  (session-id uint)
  (turn-number uint)
  (original-text (string-utf8 200))
  (mistakes (list 10 (string-ascii 100)))
  (corrected-text (string-utf8 200))
  (explanation (string-utf8 300)))
  (let
    (
      (session (unwrap! (map-get? practice-sessions session-id) err-not-found))
    )
    (map-set grammar-corrections { session-id: session-id, turn-number: turn-number } {
      original-text: original-text,
      mistakes: mistakes,
      corrected-text: corrected-text,
      explanation: explanation,
      corrected-at: stacks-block-height
    })
    
    (var-set total-corrections (+ (var-get total-corrections) u1))
    (ok true)
  )
)

;; Complete a practice session
(define-public (end-practice-session
  (session-id uint)
  (final-score uint))
  (let
    (
      (session (unwrap! (map-get? practice-sessions session-id) err-not-found))
    )
    (asserts! (get active session) err-session-closed)
    (asserts! (is-eq (get student session) tx-sender) err-unauthorized)
    (asserts! (<= final-score u100) err-invalid-input)
    
    (map-set practice-sessions session-id
      (merge session { ended-at: stacks-block-height, active: false })
    )
    
    (update-scenario-completion tx-sender (get scenario-type session) final-score)
  )
)

;; Update scenario completion stats
(define-private (update-scenario-completion (student principal) (scenario uint) (score uint))
  (let
    (
      (existing (map-get? scenario-completions { student: student, scenario: scenario }))
      (completed (if (is-some existing) (get completed-count (unwrap-panic existing)) u0))
      (best (if (is-some existing) (get best-score (unwrap-panic existing)) u0))
      (avg (if (is-some existing) (get average-score (unwrap-panic existing)) u0))
      (new-best (if (> score best) score best))
      (new-avg (/ (+ (* avg completed) score) (+ completed u1)))
    )
    (map-set scenario-completions { student: student, scenario: scenario } {
      completed-count: (+ completed u1),
      best-score: new-best,
      average-score: new-avg,
      last-attempt: stacks-block-height
    })
    (ok true)
  )
)

;; Configure feedback preferences
(define-public (set-feedback-preferences
  (immediate-correction bool)
  (native-explanations bool)
  (detailed-feedback bool)
  (pronunciation-focus bool))
  (let
    (
      (student tx-sender)
    )
    (map-set feedback-settings student {
      immediate-correction: immediate-correction,
      native-language-explanations: native-explanations,
      detailed-feedback: detailed-feedback,
      pronunciation-focus: pronunciation-focus
    })
    (ok true)
  )
)

;; Track vocabulary usage
(define-public (track-vocabulary-usage
  (word (string-utf8 50))
  (context-appropriate bool))
  (let
    (
      (student tx-sender)
      (existing (map-get? vocabulary-usage { student: student, word: word }))
      (count (if (is-some existing) (get usage-count (unwrap-panic existing)) u0))
      (first-use (if (is-some existing) (get first-used (unwrap-panic existing)) stacks-block-height))
    )
    (map-set vocabulary-usage { student: student, word: word } {
      usage-count: (+ count u1),
      first-used: first-use,
      last-used: stacks-block-height,
      context-appropriate: context-appropriate
    })
    (ok true)
  )
)


;; title: conversational-practice-engine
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

