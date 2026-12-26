// Every word on the phone (docs/plans/2026-12-25-coast-and-pages.md, 4.5 and 8; docs/plans/2026-12-24-clear-first-minute.md for the rest).
const W = {
  date: 'sunday, january 3', sample: 'sample day', details: 'Details', settings: 'Settings', close: 'Close', back: 'Back',
  first: ['One picture of how your body is doing', 'Drawn from your Apple Watch every morning.'], prompt: 'Tap one. The picture changes.',
  use: 'Use my data', look: 'Look around first', focus: m => `Focus ${m} min`, feel: 'How do you feel?', tip: 'Tap the road, the sky or the person',
  drawing: 'Drawing your own day now', now: '10:30 AM',
  focusing: { say: t => `Focus until about ${t}`, sub: m => `Then walk ${m} min`, remind: 'Remind me then', name: 'Focusing', since: t => `Since ${t}`, end: 'End focus' },
  feeling: { marks: ['drag', 'tired', 'okay', 'good', 'full'], words: ['Bad', 'Not great', 'Okay', 'Good', 'Great'], energy: 'And your energy?', optional: 'Optional', levels: ['Very low', 'Low', 'Medium', 'High', 'Very high'], save: 'Save', first: 'Pick how you feel first', tune: 'Your energy answers help the app learn you.',
    unwell: 'I’m feeling unwell', note: 'These nights won’t count toward your usual, and body alerts pause. Turns off by itself after two weeks.', said: (l, t) => `You said ${l} at ${t}` },
  set: { how: 'How it works', you: 'Your details', health: 'Apple Health', age: 'Show body age', bell: 'Notifications' },
  days: {
    rested: { cell: 'Rested', say: 'Good recovery, easy hill. High energy, clear sky', sub: 'The person is you, feeling like a kid' },
    usual: { cell: 'Usual', say: 'Normal recovery, flat road. Medium energy, clouds', sub: 'The person is you, your usual self' },
    worn: { cell: 'Worn out', say: 'Low recovery, steep hill. Low energy, rain', sub: 'The person is you, feeling old' },
  },
  names: { sky: 'Energy', hill: 'Recovery', you: 'You today' }, night: 'Last night',
  level: { high: 'High', mid: 'Medium', low: 'Low' }, tier: { good: 'Good', normal: 'Normal', low: 'Low', vlow: 'Very low' }, lean: { good: 'Downhill', normal: 'Flat', low: 'Uphill', vlow: 'Steep' },
  you: { sleptMore: 'You slept longer. You may feel like a kid today', usual: 'You slept as usual. You’re your usual self', sleptLess: 'You slept less. You may feel old today' },
  health: { title: 'Now see your own', lead: 'Longroad reads your sleep, heart and steps from Apple Health. Everything stays on this iPhone.', row: 'Everything it reads', reads: 'Sleep, heart rate, heart rate variability, steps, workouts, cardio fitness and walking speed; your birth date and sex.', fine: 'For general wellness only. Not a medical device. Talk with your doctor about medical decisions.', go: 'Continue' },
  age: { name: 'Body age', stamp: 'Updated Mon, Dec 28', lead: 'By our formula, your body age is', unit: 'yrs', line: '3 years younger than your real age, 40', is: 'Being fit, a calm heart at night and regular sleep make it younger. It moves over months, not days.',
    weeks: 'Last 12 weeks', real: 'Real age', what: 'What makes it younger or older', rows: [['Cardio fitness', 'Makes it younger'], ['Heart rate asleep', 'Makes it younger'], ['Sleep regularity', 'Makes it older']], from: 'Oct 12', to: 'Dec 28',
    how: 'Compared with typical people your age and sex, from signals that move slowly. It updates once a week, on Mondays.' },
  hub: { now: 'now', week: 'last 7 nights', weekly: 'updated weekly', steps: 'Steps', day: 'today', today: 'Today', wk: ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'], energy: { high: 'High energy', mid: 'Medium energy', low: 'Low energy' },
    usual: '7h 36m', asleep: { sleptMore: 'More than usual', usual: 'About as usual', sleptLess: 'Less than usual' }, against: { good: 'Better rested than usual', normal: 'Rested about as usual', low: 'Less rested than usual', vlow: 'Much less rested than usual' }, pace: n => `On pace for about ${n}, goal 8,000`, next: (l, t) => `${l} from about ${t}` },
  numbers: 'See the numbers',
  tap: 'Tap for more', rest: { sleptMore: t => `Slept ${t}. Feeling young?`, usual: t => `Slept ${t}, as usual`, sleptLess: t => `Slept ${t}. Feeling old?` },
  // what a touch writes on the picture: the number beside the usual for what the line was about, energy above the sky's piece,
  // recovery in the hill
  touched: { night: (t, u) => `Slept ${t}, usually ${u}`, sky: { high: 'High energy', mid: 'Medium energy', low: 'Low energy' }, hill: { good: '7-night recovery: good', normal: '7-night recovery: normal', low: '7-night recovery: low', vlow: '7-night recovery: very low' },
    walk: '5,800 steps a day, goal 8,000', recovery: 'Your body needs more rest' },
  apps: ['Camera', 'Photos', 'Maps', 'Weather', 'Notes', 'Music', 'Calendar', 'Clock'],
};
// The days: sky, tier, cause; when the energy changes; hours asleep; steps now, by bedtime and yesterday; the day's sentence, what a
// walk would make of the day, and the widget's line; and what the picture draws.
const DAYS = {
  rested: { date: 'sunday, january 3', say: 'rested', sky: 'clear', level: 'high', tier: 'good', cause: 'sleptMore', until: '2:45 PM', slept: '8h 20m', steps: ['3,240', '5,800', '5,420'], day: 'Take a 25-min walk', more: 'That brings today to about 8,300 steps', rest: 'Take a 25-min walk', deg: -6, u: .42, clip: 'child-walk--6' },
  usual: { date: 'sunday, january 10', say: 'usual', sky: 'cloudy', level: 'mid', tier: 'normal', cause: 'usual', until: '11:30 AM', slept: '7h 30m', steps: ['2,610', '5,800', '5,850'], day: 'Take a 25-min walk', more: 'That brings today to about 8,300 steps', rest: 'Take a 25-min walk', deg: 0, u: .42, clip: 'middle-walk-0' },
  worn: { date: 'sunday, january 31', say: 'worn', sky: 'rain', level: 'low', tier: 'vlow', cause: 'sleptLess', until: '12:15 PM', slept: '5h 50m', steps: ['1,180', '5,000', '5,300'], day: 'Take it easy today', rest: 'Very low recovery: easy day', deg: 18, u: .32, clip: 'old-seat-18', blink: 'old-blink-18' },
  less: { date: 'sunday, january 17', say: 'usual', sky: 'cloudy', level: 'mid', tier: 'normal', cause: 'sleptLess', until: '5:15 PM', drops: true, slept: '5h 50m', steps: ['2,940', '5,800', '5,650'], day: 'Take a 25-min walk', more: 'That brings today to about 8,300 steps', rest: 'Take a 25-min walk', deg: 0, u: .4, clip: 'old-walk-0' },
  tired: { date: 'sunday, january 24', say: 'worn', sky: 'cloudy', level: 'mid', tier: 'low', cause: 'usual', until: '5:00 PM', drops: true, slept: '7h 30m', steps: ['1,720', '4,900', '6,010'], day: 'Take it easy today', rest: 'Low recovery: take it easy', deg: 11, u: .34, clip: 'middle-walk-11' },
};
// The same days at ten past three: the widget's day line, which stands from eleven o'clock.
const PM = {
  rested: { sky: 'cloudy', level: 'mid', until: '8:30 PM', steps: ['4,400', '5,800', '5,420'], rest: 'Take a 25-min walk' },
  usual: { sky: 'clear', level: 'high', until: '8:30 PM', steps: ['4,050', '5,800', '5,850'], rest: 'Take a 25-min walk' },
  worn: { sky: 'cloudy', level: 'mid', until: '8:15 PM', steps: ['2,790', '5,000', '5,300'] },
  less: { steps: ['4,230', '5,800', '5,650'] },
  tired: { steps: ['3,340', '4,900', '6,010'] },
};
