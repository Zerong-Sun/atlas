// Standalone research prototype. No game save or runtime effects.
function newCase() {
  return { visits: 0, clues: [], guess: '', paid: false, days: 0, route: '', credit: '', letter: '' }
}

function act(card, state, key) {
  const next = {...state, clues: [...state.clues]}
  const id = card.id
  if (key === 'visit') next.visits++
  if (['a','b','open'].includes(key)) next.guess = key
  if (!state.visits || (state.paid && !['A','B'].includes(key))) return next
  if (id === 'kiln' && !state.route && ['fast','fuju','stay'].includes(key)) {
    next.route = key
    next.days += {fast:1, fuju:3, stay:2}[key]
  }
  if (id === 'gift' && !state.letter && key === 'rewrite') {
    next.letter = 'rewrite'
    next.days++
  }
  if (['letter','face'].includes(id) && !state.credit && ['name','private'].includes(key))
    next.credit = key
  if (['A','B'].includes(key) && !state.clues.includes(key)) {
    next.clues.push(key)
    if (id === 'gift' && key === 'B' && !state.letter) next.days++
    if (state.visits > 1 && state.credit === 'private') next.days++
  }
  if (key === 'settle' && state.clues.length && !state.paid) {
    next.paid = true
    if (!next.guess) next.guess = 'open'
  }
  return next
}

function phase(state) {
  if (!state.visits) return 'early'
  if (state.paid) return 'settled'
  return state.visits === 1 ? 'first' : 'revisit'
}

if (typeof module !== 'undefined') module.exports = {newCase, act, phase}
