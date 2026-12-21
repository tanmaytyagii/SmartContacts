// Static concept artboards, in points. These screens use only synthetic data.
const paths = {
  search: '<circle cx="10.5" cy="10.5" r="7.6"/><path d="m16 16 5.2 5.2"/>',
  back: '<path d="M15.5 4 7.5 12l8 8"/>',
  next: '<path d="m9 5 7 7-7 7"/>',
  right: '<path d="M3 12h17m-7-7 7 7-7 7"/>',
  down: '<path d="m5 9 7 7 7-7"/>',
  plus: '<path d="M12 4v16M4 12h16"/>',
  check: '<path d="m4 12 5 5L20 6"/>',
  close: '<circle fill="currentColor" stroke="none" cx="12" cy="12" r="11"/><path stroke="var(--field)" d="m8 8 8 8M8 16l8-8"/>',
  contacts: '<path d="M1.5 20v-1c0-6.3 14-6.3 14 0v1zm14-6c5 0 7 2.1 7 5v1h-4M15 4c5-.6 6.4 6.1.3 6.8"/><circle cx="8.5" cy="7.3" r="3.9"/>',
  settings: '<g transform="translate(12 12)"><circle r="3.6"/><path d="M-2-10h4l.9 2.4 1.9.8L7.3-8 10-5.1 8.8-2.7l.7 1.8 2 1v3.4l-2.4.8-.9 1.8.7 2.6L6 11l-2.5-1.4-1.9.6L.5 12.5h-3.7l-.9-2.6-1.6-.8-2.6.8-2.4-3 1.4-2.4-.6-1.9-2.2-1.3.2-3.4 2.6-1 .9-1.8-.8-2.4 3-2.4 2.6 1.3z" transform="scale(.9) translate(0 -1)"/></g>',
  lock: '<rect x="5" y="10.2" width="14" height="11.3" rx="2.7"/><path d="M7.6 10V7a4.4 4.4 0 0 1 8.8 0v3"/>',
  shield: '<path d="M12 2 3.5 5v6.2q0 6.5 8.5 11 8.5-4.5 8.5-11V5z"/><path d="m8.4 11.8 2.5 2.5 5-5.1"/>',
  phone: '<path fill="currentColor" stroke="none" d="M2 6.3C1 3.2 5 1 7 2.7L10 7q.8 1.2-1 3c-1.3 1.2 4 6.4 5.4 5l1.1-1.1q1-1 2.4 0l3.5 2.9c2.4 2.2-1 6.1-4.1 5C10.8 20.1 3.5 13.1 2 6.3"/>',
  message: '<path fill="currentColor" stroke="none" d="M22.8 11.5a10.8 9.3 0 0 1-13.6 9L3.5 22l1.4-3.7a10.8 9.3 0 1 1 17.9-6.8"/>',
  star: '<path d="m12 2.2 3.1 6.3 7 .9-5 4.9 1.2 7-6.3-3.4-6.3 3.4 1.2-7-5-4.9 7-.9z"/>',
  wave: '<path d="M2 10v4m4-8v12m4-16v20m4-15v10m4-13v16m4-10v4"/>',
  info: '<circle cx="12" cy="12" r="9.8"/><path d="M11 11h1v6m-1.3 0h2.6M12 7.1v.2"/>',
  mobile: '<rect x="5" y="1.8" width="14" height="20.4" rx="3"/><path d="M10 19.3h4M11 4h2"/>',
  cloud: '<path d="M6 19a5 5 0 0 1-.5-10A6.5 6.5 0 0 1 18 10a4.5 4.5 0 0 1 1 8.9M6 19h9M3 3l18 18"/>',
  person: '<circle cx="12" cy="7" r="4"/><path d="M4 20q0-6 8-6t8 6z"/>',
  mode: '<circle cx="12" cy="12" r="9.7"/><path d="M12 2.3a9.7 9.7 0 1 1 0 19.4z" fill="currentColor"/>',
  mic: '<rect x="8.2" y="2" width="7.6" height="13" rx="3.8" fill="currentColor" stroke="none"/><path d="M5.3 11a6.7 6.7 0 0 0 13.4 0M12 18v4m-3 0h6"/>'
}

function icon(name, size = 22, weight = 1.9) {
  return `<svg width="${size}" height="${size}" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="${weight}" stroke-linecap="round" stroke-linejoin="round">${paths[name]}</svg>`
}

function mark(size) {
  return `<span class="mark" style="width:${size}px;height:${size}px"><img src="../../wordmark.svg"></span>`
}
const brand = '<span class="brand">Smart<span>Contacts</span></span>'

const hardware = `
  <div class="keys"><i></i><i></i><i></i><i></i></div>
  <div class="rim"></div><div class="bezel"></div>`
const statusBar = `
  <div class="status"><span>9:41</span><div class="island"></div>
    <svg width="76" height="17" viewBox="0 0 76 17" fill="currentColor">
      <rect y="10" width="3.4" height="4.5" rx="1"/><rect x="4.7" y="7.4" width="3.4" height="7.1" rx="1"/>
      <rect x="9.4" y="4.7" width="3.4" height="9.8" rx="1"/><rect x="14.1" y="2" width="3.4" height="12.5" rx="1"/>
      <path d="M24 6Q33-2.6 42 6l-2 2Q33 1.7 26 8zm3.3 3.3Q33 4 38.7 9.3l-2 2Q33 8 29.3 11.3zm3.3 3.3q2.4-2.3 4.8 0L33 15z"/>
      <rect x="48" y="2.4" width="24" height="12" rx="3.4" stroke="currentColor" opacity=".45" fill="none"/>
      <rect x="49.5" y="3.9" width="21" height="9" rx="2.1"/><path d="M74 6q3.4 2.5 0 5" opacity=".5"/>
    </svg>
  </div>`

function tabs(active) {
  return `<div class="tabs">${['Contacts', 'Search', 'Settings'].map(label =>
    `<div class="${active === label ? 'active' : ''}">${icon(label.toLowerCase(),25,2.1)}${label}</div>`).join('')}</div>`
}
function topBar(action = '') {
  return `<header>${mark(27)}${brand}${action}</header>`
}
function field(value = '', cursor = false) {
  return `<div class="field ${value ? 'typed' : ''}">${icon('search',21,2.25)}<span>${value || 'Search by name'}${cursor ? '<b></b>' : ''}</span>${icon(value ? 'close' : 'mic',19)}</div>`
}
function back(label) {
  return `<div class="back">${icon('back',21,2.7)}${label}</div>`
}

function welcome() {
  return `<div class="orbit">
      <i></i><i></i><i></i><i></i>
      ${avatar('puja',61)}${avatar('arjun',53)}${avatar('mira',58)}${avatar('sethi',48)}
      ${mark(106)}
    </div>
    ${brand}
    <h1>Find the person,<br>not just the spelling.</h1>
    <p>Search your contacts by sound or spelling,<br>in English or Hindi.</p>
    <div class="primary">Get Started ${icon('right',20,2.5)}</div>
    <div class="lock">${icon('lock',15,2.2)} Your contacts stay on your iPhone.</div>`
}
function home() {
  const favorites = [['anika','Anika'],['sethi','Dharmender'],['puja','Puja'],['arjun','Arjun']]
  const list = {
    A: [['AM','Aarav Mehta'],['anika','Anika Rao'],['arjun','Arjun Das'],['AS','Avni Shah']],
    B: [['bella','Bela Kapoor'],['BR','Bhavik Roy']]
  }
  return `${topBar(`<span class="add">${icon('plus',23,2.1)}</span>`)}
    <h1>Contacts</h1>${field()}
    <h2>Favorites</h2>
    <div class="favorites">${favorites.map(([id,name]) => `<div>${avatar(id,63)}${name}</div>`).join('')}</div>
    <div class="directory">${Object.entries(list).map(([letter, entries]) =>
      `<strong>${letter}</strong>${entries.map(([id,name]) =>
        `<div>${avatar(id,39)}<span><b>${name.split(' ')[0]}</b>&nbsp;${name.split(' ')[1]}</span></div>`).join('')}`).join('')}</div>
    <div class="index">${'ABCDEFGHIJKLMNOPQRSTUVWXYZ#'.split('').map(x => `<b>${x}</b>`).join('')}</div>
    ${tabs('Contacts')}`
}

// Indices below refer to this four-record snapshot. The prefix groups were
// checked with SearchEngine.search for each length of "Dharmendra".
const candidates = [
  ['das', 'Dharmendra Das'], ['DB', 'Dharamendra Basu'],
  ['DG', 'Dharmendri Gill'], ['sethi', 'Dharmender Sethi']
]
function resultRow(index, reason) {
  const [id,name] = candidates[index]
  return `<div class="result">${avatar(id,51)}<div>${name}<small>${reason}</small></div>${icon('next',17,2.5)}</div>`
}
function search(count = 10, expanded = true, tap = false) {
  const query = 'Dharmendra'.slice(0,count)
  let primary = [], additional = []
  if (count < 3) additional = [1,3,0,2]
  else if (count < 5) primary = [1,3,0,2]
  else if (count < 9) primary = [3,0,2]
  else if (count === 9) { primary = [0,2]; additional = [3,1] }
  else { primary = [0]; additional = [1,2,3] }
  const prefix = count < 10 ? 'Starts with “' + query + '”' : 'Exact first name'
  const reason = (i) => count < 9 ? prefix :
    'Similar spelling · ' + ((count === 9 ? i === 1 : i === 3) ? '2 edits' : '1 edit')
  return `${topBar()}<h1>Search</h1>${field(query, count < 10)}
    ${primary.length ? `<h2>${primary.length === 1 ? 'Top match' : 'Matches'}</h2>
      <div class="group top">${primary.map(i => resultRow(i,prefix)).join('')}</div>` : ''}
    ${additional.length ? `<h2 class="more">${primary.length ? 'More possible matches' : 'Possible matches'} <span>${additional.length}</span>
        ${icon(expanded ? 'down' : 'next',17,2.6)}${tap ? '<i></i>' : ''}</h2>
      ${expanded ? `<div class="group">${additional.map(i => resultRow(i,reason(i))).join('')}</div>` : ''}` : ''}
    ${count === 10 && expanded ? `<div class="explain">${icon('info',17)} How matching works</div>` : ''}
    ${tabs('Search')}`
}
function guide(crossScript) {
  const examples = crossScript
    ? [['Rahul Sharma', 'rahul', 'राहुल शर्मा'],['धर्मेंद्र','das','Dharmendra']]
    : [['Pooja','puja','Puja'],['Shivam','shiwam','Shiwam'],['Tanmay','tanmai','Tanmai']]
  const name = crossScript ? 'Hindi & English' : 'Phonetic search'
  const help = crossScript ? 'Type a name in either script, even if it’s<br>saved in the other.' :
    'Type a name the way it sounds.'
  const badge = crossScript ? '<div class="scripts"><b>A</b><b lang="hi">अ</b></div>' : `<div class="sound">${icon('wave',37,2.3)}</div>`
  const text = name => /[\u0900-\u097f]/.test(name) ? `<span lang="hi">${name}</span>` : name
  return `${back('Search')}${badge}<h1>${name}</h1><p>${help}</p>
    <div class="examples">${examples.map(([query, id, match], i) =>
      `<div class="group">
        <div class="query">${icon('search',19,2.3)}${text(query)}
          ${crossScript ? `<small>${i ? 'Hindi' : 'English'}</small>` : ''}</div>
        <div class="result">${avatar(id,crossScript ? 58 : 46)}
          <div>${text(match)}<small>${crossScript ? 'Saved in ' + (i ? 'English' : 'Hindi') : 'Similar pronunciation'}</small></div>
          ${icon('right',19,2.3)}
        </div>
      </div>`).join('')}</div>
    <div class="primary">${icon('search',21,2.4)} Try a name</div>`
}
function details() {
  return `${back('Search')}<span class="planned">Planned feature</span>
    <div class="profile">${avatar('sethi',144)}<h1>Dharmender Sethi</h1></div>
    <div class="actions"><div>${icon('phone',25)}Call</div><div>${icon('message',25)}Message</div></div>
    <div class="group number"><small>mobile</small>+91 XXXXX XXXXX${icon('phone',21)}</div>
    <div class="group favorite">${icon('star',21)} Favorite<span></span></div>
    <h2>Why this contact?</h2>
    <div class="group reason">${icon('search',21,2.2)}<div>Dharmendra<small>Similar spelling · 2 edits</small></div></div>`
}

function settings() {
  return `${topBar()}<h1>Settings</h1>
    <div class="privacy">
      <div>${icon('shield',44,1.65)}</div>
      <h2>Private by design</h2>
      <p>Your contacts stay on your iPhone.</p>
    </div>
    <div class="group assurances">
      <div>${icon('mobile',21)} On-device search</div>
      <div>${icon('cloud',21)} No contact uploads</div>
      <div>${icon('person',21)} No account required</div>
    </div>
    <h2>Contact access</h2>
    <div class="group access">${icon('contacts')} Contacts <span>Limited</span>${icon('next',16,2.7)}</div>
    <small>Manage access in iPhone Settings.</small>
    <h2>Appearance</h2>
    <div class="group access">${icon('mode')} Theme <span>System</span>${icon('next',16,2.7)}</div>
    ${tabs('Settings')}`
}

const layouts = {
  'onboarding': ['welcome dark',welcome],
  'contacts-home': ['home',home],
  'contacts-dark': ['home dark',home],
  'fuzzy-search': ['search dark',search],
  'phonetic-search': ['guide dark',() => guide(false)],
  'multilingual-search': ['guide bilingual',() => guide(true)],
  'contact-details': ['details',details],
  'privacy-settings': ['settings',settings]
}

function phone(name, ...options) {
  const [classes, draw] = layouts[name]
  return `<div class="phone ${name}">${hardware}<section class="screen ${classes}">${statusBar}${draw(...options)}</section></div>`
}
function panel(style, content) {
  return `<div class="panel ${style}"><div class="rings"></div>${content}</div>`
}
const scenes = {
  'hero-showcase': () => panel('hero', phone('onboarding') + phone('fuzzy-search') + phone('contacts-home')),
  'light-dark-comparison': () => panel('comparison', phone('contacts-home') + phone('contacts-dark')),
  'hindi-english': () => panel('languages', `
    <div class="copy">${mark(76)}
      <h1>One search.<br><span>Two scripts.</span></h1>
      <div>Rahul Sharma ${icon('right',26)} <span lang="hi">राहुल शर्मा</span></div>
      <div><span lang="hi">धर्मेंद्र</span> ${icon('right',26)} Dharmendra</div>
    </div>${phone('multilingual-search')}`),
  'walkthrough': () => `<div class="solo animation" style="--reveal:${Number(args.get('open'))}">${phone('fuzzy-search',Number(args.get('letters')),args.has('open'),args.has('tap'))}</div>`
}
const args = new URLSearchParams(location.search)
const scene = args.get('scene')
function art(name) {
  return scenes[name] ? scenes[name]() : `<div class="solo">${phone(name)}</div>`
}
document.querySelector('main').innerHTML = scene ? art(scene) :
  ['hero-showcase',...Object.keys(layouts),'light-dark-comparison','hindi-english'].map(name =>
    `<a href="?scene=${name}">${art(name)}</a>`).join('')
