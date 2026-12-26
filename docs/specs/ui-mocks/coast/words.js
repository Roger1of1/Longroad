// Every word on the phone (docs/plans/2026-12-25-coast-and-pages.md, 4.5 and 8; docs/plans/2026-12-24-clear-first-minute.md for the rest).
const W = {
  date: 'sunday, january 3', sample: 'sample day', details: 'Details', settings: 'Settings', close: 'Close', back: 'Back',
  first: ['One picture of how your body is doing', 'Drawn from your Apple Watch every morning.'], prompt: 'Tap one. The picture changes.',
  use: 'Use my data', look: 'Look around first', focus: m => `Focus ${m} min`, feel: 'How do you feel?', tip: 'Tap the road, the sky or the person',
  drawing: 'Drawing your own day now', now: '10:30 AM',
  focusing: { say: t => `Focus until about ${t}`, sub: m => `Then walk ${m} min`, remind: 'Remind me then', name: 'Focusing', since: t => `Since ${t}`, end: 'End focus' },
  feeling: { marks: ['drag', 'tired', 'okay', 'good', 'full'], words: ['Bad', 'Not great', 'Okay', 'Good', 'Great'], energy: 'And your energy?', optional: 'Optional', levels: ['Very low', 'Low', 'Medium', 'High', 'Very high'], save: 'Save', first: 'Pick how you feel first', tune: 'Your energy answers help the app learn you.',
    unwell: 'I’m feeling unwell', note: 'These nights don’t count toward what’s normal for you, and body alerts pause. It turns off by itself after two weeks.', said: (l, t) => `You said ${l} at ${t}` },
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
    usual: '7h 36m', asleep: { sleptMore: 'More than usual', usual: 'About as usual', sleptLess: 'Less than usual' }, against: { good: 'Better rested than usual', normal: 'Rested about as usual', low: 'Less rested than usual', vlow: 'Much less rested than usual' }, pace: n => `About ${n} by bedtime, goal 8,000`, next: (l, t) => `${l} from about ${t}` },
  numbers: 'See the numbers',
  tap: 'Tap for more', rest: { sleptMore: t => `Slept ${t}. Feeling young?`, usual: t => `Slept ${t}, as usual`, sleptLess: t => `Slept ${t}. Feeling old?` },
  // what a touch writes on the picture: the number beside the usual for what the line was about, energy above the sky's piece,
  // recovery in the hill
  touched: { night: (t, u) => `Slept ${t}, usually ${u}`, sky: { high: 'High energy', mid: 'Medium energy', low: 'Low energy' }, hill: { good: '7-night recovery: good', normal: '7-night recovery: normal', low: '7-night recovery: low', vlow: '7-night recovery: very low' },
    walk: '5,800 steps a day, goal 8,000', recovery: 'Your body needs more rest' },
  apps: ['Camera', 'Photos', 'Maps', 'Weather', 'Notes', 'Music', 'Calendar', 'Clock'],
};
// The days: sky, tier, cause; when the energy changes; hours asleep; steps now, by bedtime and yesterday; the day's sentence and
// the widget's line; and what the picture draws.
const DAYS = {
  rested: { date: 'sunday, january 3', say: 'rested', sky: 'clear', level: 'high', tier: 'good', cause: 'sleptMore', until: '2:45 PM', slept: '8h 20m', steps: ['3,240', '5,800', '5,420'], day: 'Take a 25-min walk', rest: 'Take a 25-min walk', deg: -6, u: .42, clip: 'child-walk--6' },
  usual: { date: 'sunday, january 10', say: 'usual', sky: 'cloudy', level: 'mid', tier: 'normal', cause: 'usual', until: '11:30 AM', slept: '7h 30m', steps: ['2,610', '5,800', '5,850'], day: 'Take a 25-min walk', rest: 'Take a 25-min walk', deg: 0, u: .42, clip: 'middle-walk-0' },
  worn: { date: 'sunday, january 31', say: 'worn', sky: 'rain', level: 'low', tier: 'vlow', cause: 'sleptLess', until: '12:15 PM', slept: '5h 50m', steps: ['1,180', '5,000', '5,300'], day: 'Take it easy today', rest: 'Very low recovery: easy day', deg: 18, u: .32, clip: 'old-seat-18', blink: 'old-blink-18' },
  less: { date: 'sunday, january 17', say: 'usual', sky: 'cloudy', level: 'mid', tier: 'normal', cause: 'sleptLess', until: '5:15 PM', drops: true, slept: '5h 50m', steps: ['2,940', '5,800', '5,650'], day: 'Take a 25-min walk', rest: 'Take a 25-min walk', deg: 0, u: .4, clip: 'old-walk-0' },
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
// The page beside the phone, for Roger.
const FOUR = [['rested', '下坡'], ['less', '平路'], ['tired', '上坡'], ['worn', '陡坡']];
const TABS = [
  { id: 'home', name: '主页', head: '和原来一样干净', before: 'old-home', points: ['一句话，一幅画，两个按键。Rested / Usual / Worn out 拿掉了，下面那排小格子也拿掉了。', '点一下路、天空或小人，直接打开说明页。', '卡片上面那行小字只教一次：点过就没了，最多出现一天。', '背景是你那版海边。他走一步，路往后退一步。'], days: FOUR, was: '以前：背景是一块平涂，人在原地踏步。（这张是 12 月 24 日以前的样子。）' },
  { id: 'page', name: '点进去', head: '先说人话，数据放最后' },
  { id: 'first', name: '第一次打开', head: '没有教程，也没有选择题', before: 'old-first', points: ['第一屏：一句话说清这是什么，一幅示例画。', '点画里的东西就能看说明，看完关掉还在这里。', '点 Use my data：只有一页说明，然后才弹苹果的授权。', '自己的画还没好的时候，标题会写「正在画你自己的一天」。'], was: '以前：先翻几页教程，再看到一张空白格子纸。' },
  { id: 'age', name: '身体年龄', head: '点开就是一个数字', before: 'old-age', points: ['不用再点「显示」。没有区间，没有「与同龄人持平」。', '图和表都收进 See the numbers。', '新公式把差距拉开，同一个人前后对比：'], table: [['36 岁，常跑步', '34', '31'], ['36 岁，体能不错', '36', '33'], ['36 岁，普通人', '38', '36'], ['36 岁，很少动', '40', '40']], was: '以前：先看到「身体年龄遮住了」。' },
  { id: 'widget', name: '主屏幕小组件', head: '点一下，整幅画自己讲清楚', before: '', points: ['早上直接写昨晚睡了多久，也说清他为什么老、为什么小。', '11 点以后换成今天的建议。上面可以切到下午看。', '点一下：上面那行变成「你的」和「你平常的」，太阳旁边、坡上各写出一个词。', '字还在的时候再点一下，打开 app 里对应的说明页。', '白天他一直在走，累了、该歇了才坐下。'], days: FOUR, hours: ['早上 10:30', '下午 3:10'], was: '以前：没有字，走几分钟就停下不动，点了只会打开 app。（这张是按以前的排法重画的。）', warn: '样品里，小组件的海边也会动。真手机上系统限制很多，能不能也这样动，要装到你手机上试过才知道。点击也一样。' },
];
// The pages behind the taps, one at a time, each on the day that shows it best.
const PARTS = {
  hill: { name: '恢复', day: 'tired', before: 'old-hill', points: ['第一句就是结论：身体需要多休息。', '蓝框：今天怎么做。', '一条路，越往右越陡，就越需要休息。小人站在今天的位置上。', '毫秒、百分比、曲线，全在最下面的 See the numbers 里。不点就看不到。'], was: '以前：只写一个 Low，配一条「心率变异性，7 晚平均」的曲线，也没说今天该怎么做。' },
  sky: { name: '精力', day: 'usual', before: 'old-sky', points: ['顶上就是今天剩下的时间：现在中等，11:30 起高，晚上 8:30 起低。', '蓝框：最难的事放在几点。', '下面一句说明凭什么这么说：睡了多久，几点醒的。', '没有晴、多云、雨的比例了。'], was: '以前：一条晴、多云、雨的色带，建议只有「适合轻一点的活」。' },
  you: { name: '今天的你', day: 'less', before: 'old-you', points: ['第一句：睡少了，今天可能觉得自己老。', '柱子越高，睡得越久；上面站着那天的小人。虚线是你平常睡多久。', '点哪一天，就写出那天睡了多久。', '心率这些数字收进 See the numbers。'], was: '以前：七个头像排一排，没说是按什么变的。' },
  steps: { name: '步数', day: 'usual', points: ['走了多少，照这样睡前会到多少，目标多少。', '一根条就够：深色是已经走的，浅色是会走到的。'] },
};
