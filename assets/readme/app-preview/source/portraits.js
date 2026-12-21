// Original SVG portraits. Each uses the same viewBox, including the large contact view.
const people = {
  sethi:  ['#abd9e5','#b76b44','#efab77','#122234','#24436a','wave','beard'],
  das:    ['#a1e5cf','#ac6035','#e69959','#28212a','#28786e','crop','glasses'],
  puja:   ['#ffdbac','#b46538','#ed9b61','#332130','#ae4545','bun','studs'],
  shiwam: ['#c8c0ed','#995138','#d78352','#231d32','#454f9e','curl','beard'],
  tanmai: ['#bce3fc','#bf7651','#f6b782','#3c2526','#295575','crop',''],
  rahul:  ['#ffd3ab','#a95b38','#d7814b','#30262b','#136764','wave','glasses'],
  anika:  ['#eec8d6','#a75435','#d67c4b','#211c2e','#76427d','long','studs'],
  arjun:  ['#acded8','#85402b','#be6946','#191827','#275166','curl','glasses'],
  mira:   ['#b7cfed','#b9704b','#f2a777','#2d2029','#354a9c','long','glasses'],
  bella:  ['#efd3a6','#ac5e3d','#e69860','#4e2c2a','#8c4260','bun','glasses']
}

function portrait(id) {
  const [bg,shade,skin,hair,shirt,style,detail] = people[id]
  const long = style === 'long' || style === 'bun'
  const specs = detail === 'glasses'
  const cuts = {
    wave: 'M27 46C21 40 21 23 30 21C31 9 45 12 54 9Q72 3 71 17C80 18 81 37 73 46L69 42Q68 35 65 29C58 33 43 32 39 27Q30 31 31 43Z',
    crop: 'M27 46C24 36 21 21 31 20C34 7 57 18 66 10L66 17C78 17 78 36 73 46L70 43Q70 30 65 28Q57 32 37 28Q30 29 30 44Z',
    curl: 'M27 44Q17 40 21 34Q14 24 25 20Q24 12 34 13Q38 4 49 11Q57 3 64 12Q73 9 74 20Q85 23 79 32Q82 40 72 45L69 41Q69 30 64 29Q57 36 50 30Q43 36 37 30Q30 31 31 44Z',
    long: 'M24 57Q14 13 42 14C54 5 80 15 78 49L73 53Q72 35 55 27Q45 38 30 39L29 54Z',
    bun: 'M25 48Q17 12 48 14Q78 12 75 46L70 44Q69 37 57 30Q45 38 31 36L29 46Z'
  }
  return `<rect width="100" height="100" fill="${bg}"/>
    ${style === 'long' ? `<path fill="${hair}" d="M22 44Q24 19 47 23Q73 14 78 44L84 86H16Z"/>` : ''}
    ${style === 'bun' ? `<ellipse fill="${hair}" cx="52" cy="14" rx="15" ry="13"/>` : ''}
    <path fill="${shirt}" d="M5 102Q9 85 25 81L42 75H58L75 81Q91 85 95 102"/>
    <path fill="${skin}" d="M39 58H61V75L65 78Q50 95 35 78L39 75Z"/>
    <path fill="${shade}" d="M39 59H61V72Q54 80 39 79Z"/>
    <path fill="${shade}" d="M29 44C19 36 20 56 30 54M71 44C81 36 80 56 70 54"/>
    <path fill="${skin}" d="M27 37Q27 19 49 18Q75 17 73 41L71 53Q70 64 55 71Q50 73 45 71Q30 64 29 53Z"/>
    <path fill="${hair}" d="${cuts[style]}"/>
    <path d="M34 41q4-3 9-1m14 0q5-2 9 1" fill="none" stroke="${hair}" stroke-width="2.4" stroke-linecap="round"/>
    <g fill="${hair}"><ellipse cx="39" cy="47" rx="1.9" ry="2.6"/><ellipse cx="61" cy="47" rx="1.9" ry="2.6"/></g>
    <path d="M49 46l-2 8 5 .3" fill="none" stroke="${shade}" stroke-width="1.6" stroke-linecap="round"/>
    ${specs ? `<g fill="none" stroke="${hair}" stroke-width="1.9"><rect x="30" y="42" width="17" height="12" rx="5"/><rect x="53" y="42" width="17" height="12" rx="5"/><path d="M47 46Q50 44 53 46M26 43l4 2m40 0 4-2"/></g>` : ''}
    ${detail === 'beard' ? `<path fill="${hair}" d="M28 45Q34 61 41 57Q50 53 59 57Q66 61 72 45Q72 70 51 74Q30 72 28 45"/>` : ''}
    <path d="M43 59Q50 62 57 59Q51 70 43 59" fill="#fffbf1"/>
    ${long ? '<g fill="#ffd781"><circle cx="26" cy="55" r="2.6"/><circle cx="74" cy="55" r="2.6"/></g>' :
      '<path d="M38 75l12 10-9 5-10-11zm24 0L50 85l9 5 10-11z" fill="#fff" opacity=".3"/>'}
    <path d="M0 96L24 87 17 100H0M100 96L76 87 83 100H100" opacity=".08"/>`
}

function avatar(id, size) {
  const art = people[id] ? `<svg viewBox="0 0 100 100">${portrait(id)}</svg>` : id
  return `<span class="avatar ${people[id] ? '' : 'initials i-' + id}" style="--size:${size}px">${art}</span>`
}
