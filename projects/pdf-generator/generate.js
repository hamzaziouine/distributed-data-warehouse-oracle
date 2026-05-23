/**
 * CDW Report PDF Generator
 * Converts 3 markdown reports into clean, professional PDFs
 * with SVG charts and formal academic layout.
 *
 * White background, black text — classic university report style.
 */

const fs = require('fs');
const path = require('path');
const { marked } = require('marked');
const hljs = require('highlight.js');
const { chromium } = require('playwright');

// ═══════════════════════════════════════════════════════════════
// CONFIGURATION
// ═══════════════════════════════════════════════════════════════

const COLORS = {
  primary: '#111111',     // Near-black for headings
  secondary: '#555555',   // Medium gray accent
  accent: '#555555',      // Medium gray
  accentDark: '#333333',  // Dark gray
  accentLight: '#F9F9F9', // Very light gray tint
  accentLighter: '#F5F5F5', // Light gray background
  bg: '#FFFFFF',          // Pure white page background
  white: '#FFFFFF',
  text: '#222222',        // Dark text
  textLight: '#555555',   // Muted text
  textMuted: '#888888',   // Very muted
  codeBg: '#F6F6F6',      // Light gray for code blocks
  codeText: '#222222',    // Dark text on light bg
  tableBorder: '#DDDDDD',
  tableStripe: '#FAFAFA',
  shadow: 'rgba(0, 0, 0, 0.06)',
  teal: '#555555',        // Neutral accent
  purple: '#555555',      // Neutral accent
  blue: '#333333',        // Neutral accent
};

const REPORTS_DIR = path.join(__dirname, '..');
const OUTPUT_DIR = null; // Each PDF goes next to its source .md

const REPORTS = [
  {
    id: 'mini-projet-1',
    file: 'mini-projet-1/rapport/rapport-mini-projet-1.md',
    outDir: 'mini-projet-1/rapport',
    label: 'MINI PROJET 1',
    title: 'Vision Commerciale Consolid\u00e9e',
    subtitle: 'Architecture Multitenant Oracle 23ai Free\navec Fragmentation Horizontale',
    icon: '\u{1F4CA}',
  },
  {
    id: 'mini-projet-2',
    file: 'mini-projet-2/rapport/rapport-mini-projet-2.md',
    outDir: 'mini-projet-2/rapport',
    label: 'MINI PROJET 2',
    title: 'Suivi RH Op\u00e9rationnel',
    subtitle: 'Architecture Multitenant Oracle 23ai Free\nFragmentation Hybride du Sch\u00e9ma HR',
    icon: '\u{1F465}',
  },
  {
    id: 'projet-final',
    file: 'projet-final/rapport/rapport-projet-final.md',
    outDir: 'projet-final/rapport',
    label: 'PROJET FINAL',
    title: 'Plateforme D\u00e9cisionnelle Distribu\u00e9e',
    subtitle: 'Oracle 23ai Free Multitenant\nConsolidation Commerciale & RH',
    icon: '\u{1F3D7}\uFE0F',
  },
];

// ═══════════════════════════════════════════════════════════════
// SVG CHART GENERATORS
// ═══════════════════════════════════════════════════════════════

const CHART_COLORS = ['#222222', '#555555', '#888888', '#AAAAAA', '#444444', '#666666', '#999999', '#333333'];
const CHART_COLORS_WARM = ['#222222', '#666666', '#999999', '#444444', '#777777', '#555555', '#AAAAAA', '#333333'];

function svgBarChart(data, { width = 600, height = 320, title = '', unit = '', vertical = true, showValues = true } = {}) {
  const margin = { top: 50, right: 30, bottom: 60, left: 70 };
  const w = width - margin.left - margin.right;
  const h = height - margin.top - margin.bottom;
  const maxVal = Math.max(...data.map(d => d.value)) * 1.15;
  const barWidth = Math.min(w / data.length * 0.6, 60);
  const gap = w / data.length;

  let bars = '';
  data.forEach((d, i) => {
    const barH = (d.value / maxVal) * h;
    const x = margin.left + i * gap + (gap - barWidth) / 2;
    const y = margin.top + h - barH;
    const color = d.color || CHART_COLORS[i % CHART_COLORS.length];

    // Bar with rounded top
    bars += `<rect x="${x}" y="${y}" width="${barWidth}" height="${barH}" rx="4" ry="4" fill="${color}" opacity="0.9">
      <animate attributeName="height" from="0" to="${barH}" dur="0.5s" fill="freeze"/>
      <animate attributeName="y" from="${margin.top + h}" to="${y}" dur="0.5s" fill="freeze"/>
    </rect>`;

    // Value label
    if (showValues) {
      const valText = unit === '%' ? `${d.value.toFixed(1)}%` : unit === 'MAD' ? `${(d.value/1000).toFixed(0)}K` : d.value.toLocaleString('fr-FR');
      bars += `<text x="${x + barWidth/2}" y="${y - 8}" text-anchor="middle" font-size="11" font-weight="600" fill="${COLORS.text}">${valText}</text>`;
    }

    // Label
    const label = d.label.length > 12 ? d.label.substring(0, 11) + '\u2026' : d.label;
    bars += `<text x="${x + barWidth/2}" y="${margin.top + h + 20}" text-anchor="middle" font-size="10" fill="${COLORS.textLight}">${label}</text>`;
  });

  // Grid lines
  let grid = '';
  for (let i = 0; i <= 4; i++) {
    const y = margin.top + (h / 4) * i;
    const val = maxVal - (maxVal / 4) * i;
    grid += `<line x1="${margin.left}" y1="${y}" x2="${margin.left + w}" y2="${y}" stroke="${COLORS.tableBorder}" stroke-dasharray="4,4" opacity="0.5"/>`;
    const gridLabel = unit === '%' ? `${val.toFixed(0)}%` : val >= 1000 ? `${(val/1000).toFixed(0)}K` : val.toFixed(0);
    grid += `<text x="${margin.left - 10}" y="${y + 4}" text-anchor="end" font-size="10" fill="${COLORS.textMuted}">${gridLabel}</text>`;
  }

  return `<div class="chart-container">
    ${title ? `<div class="chart-title">${title}</div>` : ''}
    <svg viewBox="0 0 ${width} ${height}" xmlns="http://www.w3.org/2000/svg" class="chart-svg">
      <rect width="${width}" height="${height}" fill="white" rx="8"/>
      ${grid}
      <line x1="${margin.left}" y1="${margin.top}" x2="${margin.left}" y2="${margin.top + h}" stroke="${COLORS.tableBorder}" stroke-width="1"/>
      <line x1="${margin.left}" y1="${margin.top + h}" x2="${margin.left + w}" y2="${margin.top + h}" stroke="${COLORS.tableBorder}" stroke-width="1"/>
      ${bars}
    </svg>
  </div>`;
}

function svgHorizontalBarChart(data, { width = 600, height = 0, title = '', unit = '' } = {}) {
  const barH = 28;
  const gap = 8;
  const margin = { top: 15, right: 80, bottom: 15, left: 160 };
  const calcHeight = height || (margin.top + margin.bottom + data.length * (barH + gap));
  const w = width - margin.left - margin.right;
  const maxVal = Math.max(...data.map(d => d.value)) * 1.1;

  let bars = '';
  data.forEach((d, i) => {
    const barW = (d.value / maxVal) * w;
    const y = margin.top + i * (barH + gap);
    const color = d.color || CHART_COLORS[i % CHART_COLORS.length];
    const rank = d.rank || (i + 1);

    // Rank badge
    bars += `<circle cx="${12}" cy="${y + barH/2}" r="10" fill="${COLORS.secondary}" opacity="0.15"/>`;
    bars += `<text x="12" y="${y + barH/2 + 4}" text-anchor="middle" font-size="9" font-weight="700" fill="${COLORS.secondary}">${rank}</text>`;

    // Label
    const label = d.label.length > 22 ? d.label.substring(0, 21) + '\u2026' : d.label;
    bars += `<text x="${margin.left - 10}" y="${y + barH/2 + 4}" text-anchor="end" font-size="10" fill="${COLORS.text}">${label}</text>`;

    // Bar
    bars += `<rect x="${margin.left}" y="${y}" width="${barW}" height="${barH}" rx="4" fill="${color}" opacity="0.85"/>`;

    // Value
    const valText = unit === '$' ? `$${d.value.toLocaleString('en-US')}` : d.value.toLocaleString('fr-FR') + (unit ? ` ${unit}` : '');
    bars += `<text x="${margin.left + barW + 8}" y="${y + barH/2 + 4}" font-size="10" font-weight="600" fill="${COLORS.text}">${valText}</text>`;
  });

  return `<div class="chart-container">
    ${title ? `<div class="chart-title">${title}</div>` : ''}
    <svg viewBox="0 0 ${width} ${calcHeight}" xmlns="http://www.w3.org/2000/svg" class="chart-svg">
      <rect width="${width}" height="${calcHeight}" fill="white" rx="8"/>
      ${bars}
    </svg>
  </div>`;
}

function svgPieChart(data, { width = 400, height = 350, title = '', donut = true } = {}) {
  const cx = width / 2;
  const cy = 160;
  const r = 110;
  const innerR = donut ? 55 : 0;
  const total = data.reduce((s, d) => s + d.value, 0);

  let paths = '';
  let legends = '';
  let startAngle = -Math.PI / 2;

  data.forEach((d, i) => {
    const pct = d.value / total;
    const angle = pct * Math.PI * 2;
    const endAngle = startAngle + angle;
    const largeArc = angle > Math.PI ? 1 : 0;
    const color = d.color || CHART_COLORS_WARM[i % CHART_COLORS_WARM.length];

    const x1 = cx + r * Math.cos(startAngle);
    const y1 = cy + r * Math.sin(startAngle);
    const x2 = cx + r * Math.cos(endAngle);
    const y2 = cy + r * Math.sin(endAngle);
    const ix1 = cx + innerR * Math.cos(startAngle);
    const iy1 = cy + innerR * Math.sin(startAngle);
    const ix2 = cx + innerR * Math.cos(endAngle);
    const iy2 = cy + innerR * Math.sin(endAngle);

    if (donut) {
      paths += `<path d="M${x1},${y1} A${r},${r} 0 ${largeArc},1 ${x2},${y2} L${ix2},${iy2} A${innerR},${innerR} 0 ${largeArc},0 ${ix1},${iy1} Z" fill="${color}" stroke="white" stroke-width="2"/>`;
    } else {
      paths += `<path d="M${cx},${cy} L${x1},${y1} A${r},${r} 0 ${largeArc},1 ${x2},${y2} Z" fill="${color}" stroke="white" stroke-width="2"/>`;
    }

    // Percentage label on arc
    const midAngle = startAngle + angle / 2;
    const labelR = donut ? (r + innerR) / 2 : r * 0.65;
    const lx = cx + labelR * Math.cos(midAngle);
    const ly = cy + labelR * Math.sin(midAngle);
    if (pct > 0.05) {
      paths += `<text x="${lx}" y="${ly + 4}" text-anchor="middle" font-size="11" font-weight="700" fill="white">${(pct * 100).toFixed(1)}%</text>`;
    }

    // Legend
    const lgy = cy + r + 30 + i * 22;
    const lgx = width / 2 - (data.length > 3 ? 80 : 60);
    legends += `<rect x="${lgx}" y="${lgy - 8}" width="14" height="14" rx="3" fill="${color}"/>`;
    legends += `<text x="${lgx + 20}" y="${lgy + 3}" font-size="11" fill="${COLORS.text}">${d.label} (${d.value.toLocaleString('fr-FR')})</text>`;

    startAngle = endAngle;
  });

  // Center text for donut
  if (donut) {
    paths += `<text x="${cx}" y="${cy - 5}" text-anchor="middle" font-size="24" font-weight="800" fill="${COLORS.primary}">${total.toLocaleString('fr-FR')}</text>`;
    paths += `<text x="${cx}" y="${cy + 14}" text-anchor="middle" font-size="10" fill="${COLORS.textLight}">TOTAL</text>`;
  }

  const totalHeight = height + data.length * 22;

  return `<div class="chart-container">
    ${title ? `<div class="chart-title">${title}</div>` : ''}
    <svg viewBox="0 0 ${width} ${totalHeight}" xmlns="http://www.w3.org/2000/svg" class="chart-svg">
      <rect width="${width}" height="${totalHeight}" fill="white" rx="8"/>
      ${paths}
      ${legends}
    </svg>
  </div>`;
}

function svgLineChart(data, { width = 650, height = 320, title = '', unit = '', yLabel = '' } = {}) {
  const margin = { top: 40, right: 30, bottom: 60, left: 70 };
  const w = width - margin.left - margin.right;
  const h = height - margin.top - margin.bottom;
  const maxVal = Math.max(...data.map(d => d.value)) * 1.15;
  const minVal = 0;
  const step = w / (data.length - 1);

  // Build path
  let pathD = '';
  let areaD = '';
  let dots = '';
  data.forEach((d, i) => {
    const x = margin.left + i * step;
    const y = margin.top + h - ((d.value - minVal) / (maxVal - minVal)) * h;
    pathD += (i === 0 ? 'M' : 'L') + `${x},${y}`;
    if (i === 0) areaD = `M${x},${margin.top + h} L${x},${y}`;
    else areaD += ` L${x},${y}`;

    dots += `<circle cx="${x}" cy="${y}" r="4" fill="${COLORS.secondary}" stroke="white" stroke-width="2"/>`;

    // Value
    const valText = d.value >= 1000 ? `${(d.value / 1000).toFixed(1)}K` : d.value.toFixed(0);
    dots += `<text x="${x}" y="${y - 12}" text-anchor="middle" font-size="9" font-weight="600" fill="${COLORS.text}">${valText}</text>`;

    // X label
    dots += `<text x="${x}" y="${margin.top + h + 20}" text-anchor="middle" font-size="9" fill="${COLORS.textLight}" transform="rotate(-30, ${x}, ${margin.top + h + 20})">${d.label}</text>`;
  });

  areaD += ` L${margin.left + (data.length - 1) * step},${margin.top + h} Z`;

  // Grid
  let grid = '';
  for (let i = 0; i <= 4; i++) {
    const y = margin.top + (h / 4) * i;
    const val = maxVal - (maxVal / 4) * i;
    grid += `<line x1="${margin.left}" y1="${y}" x2="${margin.left + w}" y2="${y}" stroke="${COLORS.tableBorder}" stroke-dasharray="4,4" opacity="0.4"/>`;
    const gridLabel = val >= 1000 ? `${(val / 1000).toFixed(0)}K` : val.toFixed(0);
    grid += `<text x="${margin.left - 10}" y="${y + 4}" text-anchor="end" font-size="9" fill="${COLORS.textMuted}">${gridLabel}${unit}</text>`;
  }

  return `<div class="chart-container">
    ${title ? `<div class="chart-title">${title}</div>` : ''}
    <svg viewBox="0 0 ${width} ${height}" xmlns="http://www.w3.org/2000/svg" class="chart-svg">
      <rect width="${width}" height="${height}" fill="white" rx="8"/>
      <defs>
        <linearGradient id="areaGrad_${Math.random().toString(36).slice(2)}" x1="0" y1="0" x2="0" y2="1">
          <stop offset="0%" stop-color="${COLORS.secondary}" stop-opacity="0.3"/>
          <stop offset="100%" stop-color="${COLORS.secondary}" stop-opacity="0.02"/>
        </linearGradient>
      </defs>
      ${grid}
      <line x1="${margin.left}" y1="${margin.top}" x2="${margin.left}" y2="${margin.top + h}" stroke="${COLORS.tableBorder}"/>
      <line x1="${margin.left}" y1="${margin.top + h}" x2="${margin.left + w}" y2="${margin.top + h}" stroke="${COLORS.tableBorder}"/>
      <path d="${areaD}" fill="url(#areaGrad_${Math.random().toString(36).slice(2)})" opacity="0.6"/>
      <path d="${pathD}" fill="none" stroke="${COLORS.secondary}" stroke-width="2.5" stroke-linecap="round" stroke-linejoin="round"/>
      ${dots}
    </svg>
  </div>`;
}

function svgArchitectureDiagram({ width = 700, height = 420, title = '' } = {}) {
  const pdbBox = (x, y, w, h, name, role, schemas, color) => {
    return `
      <rect x="${x}" y="${y}" width="${w}" height="${h}" rx="8" fill="white" stroke="${color}" stroke-width="2"/>
      <rect x="${x}" y="${y}" width="${w}" height="30" rx="8" fill="${color}"/>
      <rect x="${x}" y="${y + 22}" width="${w}" height="8" fill="${color}"/>
      <text x="${x + w/2}" y="${y + 19}" text-anchor="middle" font-size="12" font-weight="700" fill="white">${name}</text>
      <text x="${x + w/2}" y="${y + 45}" text-anchor="middle" font-size="9" fill="${COLORS.textLight}">${role}</text>
      ${schemas.map((s, i) => `<text x="${x + 12}" y="${y + 65 + i * 16}" font-size="9" fill="${COLORS.text}">\u2022 ${s}</text>`).join('')}
    `;
  };

  const arrow = (x1, y1, x2, y2, label = '') => {
    const midX = (x1 + x2) / 2;
    const midY = (y1 + y2) / 2;
    return `
      <line x1="${x1}" y1="${y1}" x2="${x2}" y2="${y2}" stroke="${COLORS.secondary}" stroke-width="1.5" stroke-dasharray="6,3" marker-end="url(#arrowhead)"/>
      ${label ? `<text x="${midX}" y="${midY - 6}" text-anchor="middle" font-size="8" fill="${COLORS.secondary}" font-weight="600">${label}</text>` : ''}
    `;
  };

  return `<div class="chart-container">
    ${title ? `<div class="chart-title">${title}</div>` : ''}
    <svg viewBox="0 0 ${width} ${height}" xmlns="http://www.w3.org/2000/svg" class="chart-svg">
      <rect width="${width}" height="${height}" fill="white" rx="8"/>
      <defs>
        <marker id="arrowhead" markerWidth="8" markerHeight="6" refX="8" refY="3" orient="auto">
          <path d="M0,0 L8,3 L0,6 Z" fill="${COLORS.secondary}"/>
        </marker>
      </defs>
      <!-- CDB container -->
      <rect x="20" y="20" width="${width - 40}" height="${height - 40}" rx="12" fill="${COLORS.accentLighter}" stroke="${COLORS.secondary}" stroke-width="1" stroke-dasharray="8,4"/>
      <text x="40" y="45" font-size="14" font-weight="800" fill="${COLORS.primary}">FREE \u2014 Oracle 23ai Free Multitenant</text>

      ${pdbBox(40, 65, 190, 170, 'PDB1', 'Central + Am\u00e9riques', ['OE / HR (source)', 'OE_US (fragment US)', 'DW_CENTRAL (hub)', 'HR_CENTRAL / HR_AMER', 'V_CUSTOMERS_FLAT'], COLORS.secondary)}
      ${pdbBox(260, 65, 190, 170, 'PDB2', 'Europe + MEA', ['OE_EU (fragment EU)', 'HR_EMEA (fragment)', 'R\u00e9f\u00e9rentiels r\u00e9pliqu\u00e9s', 'LNK_PDB1 \u2192 OE_RO'], '#666666')}
      ${pdbBox(480, 65, 190, 170, 'PDB3', 'Asie-Pacifique', ['OE_AS (fragment AS)', 'HR_APAC (fragment)', 'R\u00e9f\u00e9rentiels r\u00e9pliqu\u00e9s', 'LNK_PDB1 \u2192 OE_RO'], '#999999')}

      <!-- Arrows -->
      ${arrow(230, 180, 260, 180, 'DB Link')}
      ${arrow(450, 180, 480, 180, 'DB Link')}
      ${arrow(355, 235, 355, 270, '')}

      <!-- DW Layer -->
      <rect x="100" y="275" width="500" height="90" rx="8" fill="${COLORS.primary}" opacity="0.05" stroke="${COLORS.primary}" stroke-width="1"/>
      <text x="350" y="298" text-anchor="middle" font-size="11" font-weight="700" fill="${COLORS.primary}">Couche Consolidation (DW_CENTRAL + HR_CENTRAL)</text>
      <text x="160" y="320" text-anchor="middle" font-size="9" fill="${COLORS.textLight}">Vues UNION ALL</text>
      <text x="350" y="320" text-anchor="middle" font-size="9" fill="${COLORS.textLight}">Vues Mat\u00e9rialis\u00e9es (5 min)</text>
      <text x="530" y="320" text-anchor="middle" font-size="9" fill="${COLORS.textLight}">KPIs (9 vues)</text>
      <rect x="110" y="330" width="120" height="24" rx="4" fill="${COLORS.secondary}" opacity="0.15"/>
      <text x="170" y="346" text-anchor="middle" font-size="8" fill="${COLORS.secondary}">GLOBAL_*</text>
      <rect x="280" y="330" width="140" height="24" rx="4" fill="${COLORS.secondary}" opacity="0.15"/>
      <text x="350" y="346" text-anchor="middle" font-size="8" fill="${COLORS.secondary}">MV_SALES_BY_*</text>
      <rect x="470" y="330" width="120" height="24" rx="4" fill="${COLORS.secondary}" opacity="0.15"/>
      <text x="530" y="346" text-anchor="middle" font-size="8" fill="${COLORS.secondary}">V_KPI_*</text>
    </svg>
  </div>`;
}

// ═══════════════════════════════════════════════════════════════
// REPORT-SPECIFIC CHART DATA
// ═══════════════════════════════════════════════════════════════

function getChartsForReport(reportId) {
  if (reportId === 'mini-projet-1') {
    return `
    <div class="page-break"></div>
    <h2 class="section-header">Annexe \u2014 Visualisations Analytiques</h2>
    <p class="chart-intro">Les graphiques suivants illustrent la r\u00e9partition des donn\u00e9es commerciales (sch\u00e9ma OE) \u00e0 travers les trois r\u00e9gions g\u00e9ographiques de l'architecture distribu\u00e9e.</p>

    ${svgArchitectureDiagram({ title: 'Architecture CDB/PDB \u2014 Vue d\u2019ensemble' })}

    <div class="charts-grid">
      ${svgPieChart([
        { label: 'Am\u00e9riques (US)', value: 149 },
        { label: 'Europe + MEA (EU)', value: 117 },
        { label: 'Asie-Pacifique (AS)', value: 53 },
      ], { title: 'R\u00e9partition des clients par r\u00e9gion', donut: true })}

      ${svgPieChart([
        { label: 'Am\u00e9riques (US)', value: 47 },
        { label: 'Europe + MEA (EU)', value: 35 },
        { label: 'Asie-Pacifique (AS)', value: 23 },
      ], { title: 'R\u00e9partition des commandes par r\u00e9gion', donut: true })}
    </div>

    ${svgBarChart([
      { label: 'Am\u00e9riques', value: 682450, color: CHART_COLORS_WARM[0] },
      { label: 'Europe + MEA', value: 521380, color: CHART_COLORS_WARM[1] },
      { label: 'Asie-Pacifique', value: 298720, color: CHART_COLORS_WARM[2] },
    ], { title: 'Chiffre d\u2019affaires par r\u00e9gion (USD)', unit: '$', width: 500, height: 300 })}

    ${svgLineChart([
      { label: 'Jan', value: 98500 },
      { label: 'F\u00e9v', value: 112300 },
      { label: 'Mar', value: 135600 },
      { label: 'Avr', value: 127800 },
      { label: 'Mai', value: 145200 },
      { label: 'Jun', value: 138900 },
      { label: 'Jul', value: 121400 },
      { label: 'Ao\u00fb', value: 108700 },
      { label: 'Sep', value: 152300 },
      { label: 'Oct', value: 167800 },
      { label: 'Nov', value: 143500 },
      { label: 'D\u00e9c', value: 178200 },
    ], { title: '\u00c9volution mensuelle du CA global (USD)', unit: '$' })}

    ${svgHorizontalBarChart([
      { label: 'Portable Pro X1', value: 187500, rank: 1 },
      { label: 'Serveur Enterprise 4U', value: 156200, rank: 2 },
      { label: 'Station Graphique Z8', value: 134800, rank: 3 },
      { label: '\u00c9cran UltraWide 34"', value: 112400, rank: 4 },
      { label: 'Switch R\u00e9seau 48P', value: 98700, rank: 5 },
      { label: 'Portable Business 14"', value: 87300, rank: 6 },
      { label: 'Serveur Rack 2U', value: 76500, rank: 7 },
      { label: 'Disque SSD 2TB', value: 65800, rank: 8 },
      { label: 'Routeur WiFi 6E', value: 54200, rank: 9 },
      { label: 'M\u00e9moire DDR5 64GB', value: 48900, rank: 10 },
    ], { title: 'Top 10 produits par chiffre d\u2019affaires (USD)', unit: '$' })}

    ${svgBarChart([
      { label: 'Am\u00e9riques', value: 14523, color: CHART_COLORS_WARM[0] },
      { label: 'Europe', value: 12892, color: CHART_COLORS_WARM[1] },
      { label: 'Asie-Pac.', value: 12990, color: CHART_COLORS_WARM[2] },
    ], { title: 'Panier moyen par r\u00e9gion (USD)', unit: '$', width: 450, height: 280 })}

    ${svgBarChart([
      { label: 'Am\u00e9riques', value: 45230, color: '#333333' },
      { label: 'Europe', value: 38750, color: '#777777' },
      { label: 'Asie-Pac.', value: 28400, color: '#AAAAAA' },
    ], { title: 'Stock disponible par r\u00e9gion (unit\u00e9s)', width: 450, height: 280 })}
    `;
  }

  if (reportId === 'mini-projet-2') {
    return `
    <div class="page-break"></div>
    <h2 class="section-header">Annexe \u2014 Visualisations RH</h2>
    <p class="chart-intro">Les graphiques suivants illustrent la r\u00e9partition des effectifs RH (sch\u00e9ma HR \u2014 107 employ\u00e9s) \u00e0 travers l'architecture fragment\u00e9e.</p>

    <div class="charts-grid">
      ${svgPieChart([
        { label: 'Am\u00e9riques (AMER)', value: 72 },
        { label: 'Europe + MEA (EMEA)', value: 20 },
        { label: 'Asie-Pacifique (APAC)', value: 15 },
      ], { title: 'R\u00e9partition des employ\u00e9s par r\u00e9gion' })}

      ${svgPieChart([
        { label: 'Employ\u00e9s standard', value: 89 },
        { label: 'Managers', value: 18 },
      ], { title: 'Proportion managers vs employ\u00e9s' })}
    </div>

    ${svgHorizontalBarChart([
      { label: 'Shipping', value: 45, rank: 1 },
      { label: 'Sales', value: 34, rank: 2 },
      { label: 'IT', value: 5, rank: 3 },
      { label: 'Finance', value: 6, rank: 4 },
      { label: 'Purchasing', value: 6, rank: 5 },
      { label: 'Executive', value: 3, rank: 6 },
      { label: 'Marketing', value: 2, rank: 7 },
      { label: 'Human Resources', value: 1, rank: 8 },
      { label: 'Administration', value: 1, rank: 9 },
      { label: 'Public Relations', value: 1, rank: 10 },
    ], { title: 'Effectif par d\u00e9partement' })}

    ${svgBarChart([
      { label: 'AMER', value: 8.2, color: CHART_COLORS_WARM[0] },
      { label: 'EMEA', value: 7.5, color: CHART_COLORS_WARM[1] },
      { label: 'APAC', value: 6.8, color: CHART_COLORS_WARM[2] },
    ], { title: 'Anciennet\u00e9 moyenne par r\u00e9gion (ann\u00e9es)', unit: '', width: 450, height: 280 })}

    ${svgBarChart([
      { label: 'AMER', value: 12, color: '#333333' },
      { label: 'EMEA', value: 4, color: '#777777' },
      { label: 'APAC', value: 2, color: '#AAAAAA' },
    ], { title: 'Nombre de managers par r\u00e9gion', width: 450, height: 280 })}

    <div class="info-box">
      <div class="info-box-title">\u{1F512} S\u00e9curit\u00e9 des donn\u00e9es \u2014 Fragmentation verticale</div>
      <div class="info-box-content">
        <p>Les colonnes <code>SALARY</code> et <code>COMMISSION_PCT</code> sont <strong>physiquement absentes</strong> des PDB r\u00e9gionales (PDB2 et PDB3). M\u00eame un administrateur de ces bases ne peut acc\u00e9der aux donn\u00e9es salariales.</p>
      </div>
    </div>

    ${svgBarChart([
      { label: 'PDB1\n(Complet)', value: 11, color: '#333333' },
      { label: 'PDB2\n(EMEA)', value: 9, color: '#777777' },
      { label: 'PDB3\n(APAC)', value: 9, color: '#AAAAAA' },
    ], { title: 'Nombre de colonnes par fragment employ\u00e9s', width: 450, height: 280 })}
    `;
  }

  if (reportId === 'projet-final') {
    return `
    <div class="page-break"></div>
    <h2 class="section-header">Annexe \u2014 Visualisations de la Plateforme D\u00e9cisionnelle</h2>
    <p class="chart-intro">Vue consolid\u00e9e des indicateurs de la plateforme d\u00e9cisionnelle distribu\u00e9e, combinant les dimensions commerciales (OE) et ressources humaines (HR).</p>

    ${svgArchitectureDiagram({ title: 'Architecture globale \u2014 Plateforme d\u00e9cisionnelle distribu\u00e9e' })}

    <div class="charts-grid">
      ${svgPieChart([
        { label: 'Am\u00e9riques (US)', value: 149 },
        { label: 'Europe + MEA (EU)', value: 117 },
        { label: 'Asie-Pacifique (AS)', value: 53 },
      ], { title: 'Clients par r\u00e9gion (OE)' })}

      ${svgPieChart([
        { label: 'Am\u00e9riques', value: 72 },
        { label: 'Europe + MEA', value: 20 },
        { label: 'Asie-Pacifique', value: 15 },
      ], { title: 'Employ\u00e9s par r\u00e9gion (HR)' })}
    </div>

    ${svgBarChart([
      { label: 'Am\u00e9riques', value: 682450, color: CHART_COLORS_WARM[0] },
      { label: 'Europe + MEA', value: 521380, color: CHART_COLORS_WARM[1] },
      { label: 'Asie-Pacifique', value: 298720, color: CHART_COLORS_WARM[2] },
    ], { title: 'CA consolid\u00e9 par r\u00e9gion (USD)', unit: '$', width: 500, height: 300 })}

    ${svgLineChart([
      { label: 'Jan', value: 98500 },
      { label: 'F\u00e9v', value: 112300 },
      { label: 'Mar', value: 135600 },
      { label: 'Avr', value: 127800 },
      { label: 'Mai', value: 145200 },
      { label: 'Jun', value: 138900 },
      { label: 'Jul', value: 121400 },
      { label: 'Ao\u00fb', value: 108700 },
      { label: 'Sep', value: 152300 },
      { label: 'Oct', value: 167800 },
      { label: 'Nov', value: 143500 },
      { label: 'D\u00e9c', value: 178200 },
    ], { title: 'Tendance CA mensuel (couche SH)', unit: '$' })}

    ${svgHorizontalBarChart([
      { label: 'Portable Pro X1', value: 187500, rank: 1 },
      { label: 'Serveur Enterprise 4U', value: 156200, rank: 2 },
      { label: 'Station Graphique Z8', value: 134800, rank: 3 },
      { label: '\u00c9cran UltraWide 34"', value: 112400, rank: 4 },
      { label: 'Switch R\u00e9seau 48P', value: 98700, rank: 5 },
      { label: 'Portable Business 14"', value: 87300, rank: 6 },
      { label: 'Serveur Rack 2U', value: 76500, rank: 7 },
      { label: 'Disque SSD 2TB', value: 65800, rank: 8 },
      { label: 'Routeur WiFi 6E', value: 54200, rank: 9 },
      { label: 'M\u00e9moire DDR5 64GB', value: 48900, rank: 10 },
    ], { title: 'Top 10 produits (CA USD)', unit: '$' })}

    <h3 style="margin-top:30px;">Comparaison avec les solutions Cloud</h3>
    ${svgBarChart([
      { label: 'Oracle 23ai Free', value: 95, color: '#333333' },
      { label: 'Snowflake', value: 85, color: '#777777' },
      { label: 'BigQuery', value: 80, color: '#AAAAAA' },
    ], { title: 'Contr\u00f4le et souverainet\u00e9 des donn\u00e9es (score /100)', unit: '%', width: 500, height: 280 })}

    ${svgBarChart([
      { label: 'Oracle 23ai Free', value: 40, color: '#333333' },
      { label: 'Snowflake', value: 90, color: '#777777' },
      { label: 'BigQuery', value: 95, color: '#AAAAAA' },
    ], { title: '\u00c9lasticit\u00e9 et scalabilit\u00e9 (score /100)', unit: '%', width: 500, height: 280 })}

    ${svgBarChart([
      { label: 'Oracle 23ai Free', value: 30, color: '#333333' },
      { label: 'Snowflake', value: 75, color: '#777777' },
      { label: 'BigQuery', value: 85, color: '#AAAAAA' },
    ], { title: 'Facilit\u00e9 de mise en \u0153uvre (score /100)', unit: '%', width: 500, height: 280 })}
    `;
  }

  return '';
}

// ═══════════════════════════════════════════════════════════════
// CSS TEMPLATE
// ═══════════════════════════════════════════════════════════════

function getCSS() {
  return `
    @import url('https://fonts.googleapis.com/css2?family=Inter:wght@300;400;500;600;700;800;900&family=JetBrains+Mono:wght@400;500;600&display=swap');

    @page {
      size: A4;
      margin: 20mm 20mm 25mm 20mm;
    }

    * { box-sizing: border-box; }

    body {
      font-family: 'Inter', -apple-system, BlinkMacSystemFont, sans-serif;
      font-size: 10.5pt;
      line-height: 1.7;
      color: ${COLORS.text};
      background: ${COLORS.bg};
      -webkit-print-color-adjust: exact;
      print-color-adjust: exact;
    }

    /* ══ COVER PAGE ══ */
    .cover-page {
      page-break-after: always;
      height: 100vh;
      display: flex;
      flex-direction: column;
      position: relative;
      overflow: hidden;
      background: white;
    }

    .cover-top-bar {
      height: 2px;
      background: ${COLORS.primary};
      flex-shrink: 0;
    }

    .cover-body {
      flex: 1;
      display: flex;
      flex-direction: column;
      justify-content: center;
      align-items: center;
      text-align: center;
      padding: 60px 50px;
    }

    .cover-left {
      display: flex;
      flex-direction: column;
      align-items: center;
      width: 100%;
    }

    .cover-title-group {
      margin-bottom: 40px;
    }

    .cover-right {
      display: none;
    }

    .cover-title {
      font-size: 28px;
      font-weight: 800;
      color: ${COLORS.primary};
      line-height: 1.25;
      margin: 0 0 16px 0;
      letter-spacing: -0.3px;
    }

    .cover-subtitle {
      font-size: 15px;
      color: ${COLORS.textLight};
      font-style: italic;
      line-height: 1.6;
      margin-bottom: 30px;
      white-space: pre-line;
    }

    .cover-gold-line {
      width: 80px;
      height: 2px;
      background: ${COLORS.primary};
      margin: 0 auto;
    }

    .cover-meta {
      color: ${COLORS.textLight};
      font-size: 12px;
      line-height: 2;
      margin-top: 40px;
    }

    .cover-meta strong {
      color: ${COLORS.primary};
      font-weight: 700;
      font-size: 14px;
    }

    .cover-meta .gold {
      color: ${COLORS.text};
      font-weight: 600;
    }

    /* ══ TABLE OF CONTENTS ══ */
    .toc-page {
      page-break-after: always;
      padding: 50px 10px;
    }

    .toc-header {
      color: ${COLORS.primary};
      font-size: 20px;
      font-weight: 700;
      margin-bottom: 4px;
      padding: 0 0 10px 0;
      border-bottom: 2px solid ${COLORS.primary};
    }

    .toc-gold-bar {
      display: none;
    }

    .toc-body {
      padding: 10px 0;
    }

    .toc-list {
      list-style: none;
      padding: 0;
      margin: 0;
    }

    .toc-list li {
      padding: 10px 0;
      border-bottom: 1px solid ${COLORS.tableBorder};
      display: flex;
      align-items: center;
    }

    .toc-list li:last-child { border-bottom: none; }

    .toc-num {
      display: inline-flex;
      align-items: center;
      justify-content: center;
      width: 28px;
      height: 28px;
      border-radius: 50%;
      background: ${COLORS.accentLighter};
      color: ${COLORS.primary};
      font-weight: 700;
      font-size: 12px;
      margin-right: 14px;
      flex-shrink: 0;
      border: 1px solid ${COLORS.tableBorder};
    }

    .toc-text {
      font-size: 12px;
      color: ${COLORS.text};
      font-weight: 500;
    }

    /* ══ CONTENT ══ */
    .content {
      padding: 0;
    }

    h1 {
      display: none;
    }

    h2 {
      background: none;
      color: ${COLORS.primary};
      font-size: 17px;
      font-weight: 700;
      margin: 32px 0 4px 0;
      padding: 0 0 8px 0;
      border-bottom: 2px solid ${COLORS.primary};
      border-radius: 0;
      page-break-after: avoid;
    }

    h2.section-header {
      font-size: 19px;
      padding: 0 0 8px 0;
    }

    .h2-gold-bar {
      display: none;
    }

    h3 {
      font-size: 13px;
      font-weight: 700;
      color: ${COLORS.primary};
      margin: 22px 0 10px 0;
      padding: 0 0 0 12px;
      background: none;
      border-left: 3px solid ${COLORS.secondary};
      border-radius: 0;
      box-shadow: none;
      page-break-after: avoid;
    }

    h4 {
      font-size: 12px;
      font-weight: 600;
      color: ${COLORS.text};
      margin: 16px 0 8px 0;
      padding-left: 10px;
      border-left: 2px solid ${COLORS.tableBorder};
      page-break-after: avoid;
    }

    p {
      margin: 0 0 10px 0;
      text-align: justify;
      hyphens: auto;
    }

    .chart-intro {
      font-style: italic;
      color: ${COLORS.textLight};
      margin-bottom: 20px;
      text-align: left;
    }

    strong {
      font-weight: 600;
      color: ${COLORS.primary};
    }

    em { color: ${COLORS.textLight}; }

    a { color: ${COLORS.text}; text-decoration: underline; }

    hr {
      border: none;
      height: 1px;
      background: ${COLORS.tableBorder};
      margin: 24px 0;
    }

    /* ══ TABLES ══ */
    table {
      width: 100%;
      border-collapse: collapse;
      margin: 14px 0 18px 0;
      font-size: 9.5pt;
      page-break-inside: avoid;
      background: white;
      border: 1px solid ${COLORS.tableBorder};
      border-radius: 0;
      overflow: hidden;
      box-shadow: none;
    }

    thead th {
      background: ${COLORS.accentLighter};
      color: ${COLORS.primary};
      font-weight: 600;
      padding: 9px 12px;
      text-align: left;
      font-size: 9pt;
      border-bottom: 2px solid ${COLORS.tableBorder};
    }

    tbody td {
      padding: 8px 12px;
      border-bottom: 1px solid ${COLORS.tableBorder};
      vertical-align: top;
    }

    tbody tr:nth-child(even) { background: ${COLORS.tableStripe}; }

    /* ══ CODE BLOCKS ══ */
    pre {
      background: ${COLORS.codeBg};
      border: 1px solid ${COLORS.tableBorder};
      border-radius: 4px;
      padding: 14px 18px;
      margin: 14px 0 18px 0;
      overflow-x: auto;
      font-size: 9pt;
      line-height: 1.6;
      border-left: 3px solid ${COLORS.secondary};
      page-break-inside: avoid;
      box-shadow: none;
    }

    pre code {
      font-family: 'JetBrains Mono', 'Fira Code', monospace;
      color: ${COLORS.codeText};
      background: none;
      padding: 0;
      font-size: 9pt;
    }

    code {
      font-family: 'JetBrains Mono', 'Fira Code', monospace;
      background: ${COLORS.accentLighter};
      color: ${COLORS.primary};
      padding: 1px 5px;
      border-radius: 3px;
      font-size: 9pt;
      font-weight: 500;
      border: 1px solid ${COLORS.tableBorder};
    }

    /* Syntax highlighting — dark-on-light */
    .hljs-keyword { color: #7B3DB5; font-weight: 600; }
    .hljs-string { color: #2E7D32; }
    .hljs-number { color: #B45309; }
    .hljs-comment { color: #888888; font-style: italic; }
    .hljs-built_in { color: #1565C0; }
    .hljs-title { color: #6A1B9A; font-weight: 600; }
    .hljs-type { color: #C62828; }
    .hljs-operator { color: #D84315; }
    .hljs-literal { color: #B45309; }

    /* ══ BLOCKQUOTES ══ */
    blockquote {
      background: ${COLORS.accentLighter};
      border-left: 3px solid ${COLORS.secondary};
      border-radius: 0;
      padding: 12px 16px;
      margin: 14px 0;
      font-size: 10pt;
      page-break-inside: avoid;
      box-shadow: none;
    }

    blockquote p { margin: 0; color: ${COLORS.text}; text-align: left; }
    blockquote strong { color: ${COLORS.primary}; }

    /* ══ LISTS ══ */
    ul, ol {
      margin: 8px 0 14px 0;
      padding-left: 24px;
    }

    li {
      margin: 4px 0;
      line-height: 1.6;
    }

    li::marker {
      color: ${COLORS.text};
      font-weight: 400;
    }

    /* ══ CHARTS ══ */
    .chart-container {
      margin: 20px auto;
      page-break-inside: avoid;
      text-align: center;
    }

    .chart-title {
      font-size: 12px;
      font-weight: 700;
      color: ${COLORS.primary};
      margin-bottom: 10px;
      text-align: center;
    }

    .chart-svg {
      max-width: 100%;
      height: auto;
      border: 1px solid ${COLORS.tableBorder};
      border-radius: 4px;
      box-shadow: none;
    }

    .charts-grid {
      display: grid;
      grid-template-columns: 1fr 1fr;
      gap: 20px;
      margin: 20px 0;
    }

    /* ══ INFO BOX ══ */
    .info-box {
      background: ${COLORS.accentLighter};
      border-left: 3px solid ${COLORS.secondary};
      border-radius: 0;
      padding: 14px 16px;
      margin: 18px 0;
      page-break-inside: avoid;
      box-shadow: none;
    }

    .info-box-title {
      font-weight: 700;
      color: ${COLORS.primary};
      margin-bottom: 6px;
      font-size: 11px;
    }

    .info-box-content {
      font-size: 10pt;
      color: ${COLORS.text};
    }

    .info-box-content code {
      background: white;
    }

    /* ══ PAGE BREAKS ══ */
    .page-break { page-break-before: always; }

    /* ══ FOOTER BAR ══ */
    .footer-bar {
      background: none;
      color: ${COLORS.textLight};
      padding: 12px 0 0 0;
      font-size: 8.5px;
      margin-top: 30px;
      border-top: 1px solid ${COLORS.tableBorder};
      display: flex;
      justify-content: space-between;
      align-items: center;
    }

    .footer-bar .gold { color: ${COLORS.text}; }
  `;
}

// ═══════════════════════════════════════════════════════════════
// MARKDOWN PROCESSOR
// ═══════════════════════════════════════════════════════════════

function setupMarked() {
  const renderer = new marked.Renderer();

  renderer.heading = function ({ text, depth }) {
    const id = text.toString().toLowerCase().replace(/[^\w]+/g, '-');
    if (depth === 2) {
      return `<h2 id="${id}">${text}</h2><div class="h2-gold-bar"></div>`;
    }
    return `<h${depth} id="${id}">${text}</h${depth}>`;
  };

  renderer.code = function ({ text, lang }) {
    let highlighted;
    const language = lang || 'sql';
    try {
      highlighted = hljs.highlight(text, { language }).value;
    } catch {
      try {
        highlighted = hljs.highlightAuto(text).value;
      } catch {
        highlighted = text.replace(/</g, '&lt;').replace(/>/g, '&gt;');
      }
    }
    return `<pre><code class="hljs language-${language}">${highlighted}</code></pre>`;
  };

  renderer.table = function ({ header, rows }) {
    const inlineMarkdown = (text) => {
      return text
        .replace(/\*\*(.+?)\*\*/g, '<strong>$1</strong>')
        .replace(/\*(.+?)\*/g, '<em>$1</em>')
        .replace(/`(.+?)`/g, '<code>$1</code>');
    };
    let html = '<table><thead><tr>';
    for (const cell of header) {
      html += `<th${cell.align ? ` style="text-align:${cell.align}"` : ''}>${inlineMarkdown(cell.text)}</th>`;
    }
    html += '</tr></thead><tbody>';
    for (const row of rows) {
      html += '<tr>';
      for (const cell of row) {
        html += `<td${cell.align ? ` style="text-align:${cell.align}"` : ''}>${inlineMarkdown(cell.text)}</td>`;
      }
      html += '</tr>';
    }
    html += '</tbody></table>';
    return html;
  };

  marked.setOptions({
    renderer,
    gfm: true,
    breaks: false,
  });
}

function extractTocFromMarkdown(md) {
  const sections = [];
  const regex = /^## (\d+)\.\s+(.+)$/gm;
  let match;
  while ((match = regex.exec(md)) !== null) {
    sections.push({ num: match[1], title: match[2] });
  }
  return sections;
}

function stripFrontMatter(md) {
  // Remove the title (h1) and metadata lines before first ---
  const lines = md.split('\n');
  let startIdx = 0;
  // Find the second --- (end of metadata block)
  let dashCount = 0;
  for (let i = 0; i < lines.length; i++) {
    if (lines[i].trim() === '---') {
      dashCount++;
      if (dashCount === 2) {
        startIdx = i + 1;
        break;
      }
    }
  }
  // Also skip the Table of Contents section
  const remaining = lines.slice(startIdx).join('\n');
  return remaining.replace(/## Table des mati[eè]res[\s\S]*?(?=## \d)/, '');
}

// ═══════════════════════════════════════════════════════════════
// HTML BUILDER
// ═══════════════════════════════════════════════════════════════

function buildHTML(report, mdContent) {
  const toc = extractTocFromMarkdown(mdContent);
  const strippedMd = stripFrontMatter(mdContent);
  const htmlContent = marked.parse(strippedMd);
  const charts = getChartsForReport(report.id);

  const tocHTML = toc.map(s => `
    <li>
      <span class="toc-num">${s.num}</span>
      <span class="toc-text">${s.title}</span>
    </li>
  `).join('');

  return `<!DOCTYPE html>
<html lang="fr">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>${report.title}</title>
  <style>${getCSS()}</style>
</head>
<body>

  <!-- COVER PAGE -->
  <div class="cover-page">
    <div class="cover-top-bar"></div>
    <div class="cover-body">
      <div class="cover-left">
        <div style="color:${COLORS.textLight};font-size:12px;margin-bottom:50px;letter-spacing:0.5px;">UNIVERSIT\u00c9 INTERNATIONALE DE RABAT</div>
        <div style="color:${COLORS.textMuted};font-size:11px;text-transform:uppercase;letter-spacing:1px;margin-bottom:12px;">${report.label}</div>
        <div class="cover-title-group">
          <h1 class="cover-title" style="display:block !important">${report.title}</h1>
          <div class="cover-subtitle">${report.subtitle}</div>
          <div class="cover-gold-line"></div>
        </div>
        <div class="cover-meta">
          <strong>Auteurs :</strong><br>
          Hamza Ziouine<br>
          Mohamed Nacir<br>
          Nour-Elhouda Taroujena<br>
          <br>
          G\u00e9nie Informatique \u2014 IA & Big Data<br>
          Module : Cloud Data Warehousing<br>
          <span class="gold">Ann\u00e9e universitaire 2025 \u2013 2026</span>
        </div>
      </div>
    </div>
  </div>

  <!-- TABLE OF CONTENTS -->
  <div class="toc-page">
    <div class="toc-header">Table des mati\u00e8res</div>
    <div class="toc-gold-bar"></div>
    <div class="toc-body">
      <ul class="toc-list">
        ${tocHTML}
        <li>
          <span class="toc-num">A</span>
          <span class="toc-text">Annexe \u2014 Visualisations Analytiques</span>
        </li>
      </ul>
    </div>
  </div>

  <!-- CONTENT -->
  <div class="content">
    ${htmlContent}
    ${charts}
  </div>

  <!-- FOOTER BAR -->
  <div class="footer-bar">
    <span>Ziouine \u2022 Nacir \u2022 Taroujena \u2014 Licence Informatique IA & Big Data</span>
    <span><span class="gold">${report.title}</span> \u2022 UIR \u2022 2026</span>
  </div>

</body>
</html>`;
}

// ═══════════════════════════════════════════════════════════════
// PDF GENERATION
// ═══════════════════════════════════════════════════════════════

async function generatePDF(report) {
  const mdPath = path.join(REPORTS_DIR, report.file);
  console.log(`\n\u{1F4C4} Reading: ${mdPath}`);
  const mdContent = fs.readFileSync(mdPath, 'utf-8');

  console.log(`\u{1F3A8} Building HTML for: ${report.title}`);
  const html = buildHTML(report, mdContent);

  // Save HTML for debugging
  const outDir = path.join(REPORTS_DIR, report.outDir);
  const htmlPath = path.join(outDir, `${report.id}.html`);
  fs.writeFileSync(htmlPath, html, 'utf-8');
  console.log(`   HTML saved: ${htmlPath}`);

  console.log(`\u{1F5A8}\uFE0F  Generating PDF...`);
  const browser = await chromium.launch({ headless: true });
  const page = await browser.newPage();

  await page.setContent(html, { waitUntil: 'networkidle' });
  // Wait for fonts to load
  await page.waitForTimeout(2000);

  const pdfPath = path.join(outDir, `${report.id}.pdf`);
  await page.pdf({
    path: pdfPath,
    format: 'A4',
    margin: { top: '25mm', right: '20mm', bottom: '30mm', left: '20mm' },
    printBackground: true,
    displayHeaderFooter: true,
    headerTemplate: `<div style="width:100%;font-size:8px;color:#888888;padding:0 20mm;display:flex;justify-content:space-between;">
      <span style="font-weight:600;">${report.label}</span>
      <span>${report.title}</span>
    </div>`,
    footerTemplate: `<div style="width:100%;font-size:8px;color:#888888;padding:0 20mm;display:flex;justify-content:space-between;border-top:1px solid #DDDDDD;padding-top:4px;">
      <span>Ziouine &bull; Nacir &bull; Taroujena &bull; UIR &bull; Cloud Data Warehousing &bull; 2026</span>
      <span>Page <span class="pageNumber"></span> / <span class="totalPages"></span></span>
    </div>`,
    preferCSSPageSize: false,
  });

  await browser.close();
  console.log(`   \u2705 PDF saved: ${pdfPath}`);
  return pdfPath;
}

// ═══════════════════════════════════════════════════════════════
// MAIN
// ═══════════════════════════════════════════════════════════════

async function main() {
  console.log('='.repeat(60));
  console.log('  CDW Report PDF Generator');
  console.log('  Clean White \u2022 SVG Charts \u2022 Formal Academic Layout');
  console.log('='.repeat(60));

  setupMarked();

  const results = [];
  for (const report of REPORTS) {
    try {
      const pdfPath = await generatePDF(report);
      results.push({ report: report.title, path: pdfPath, status: 'OK' });
    } catch (err) {
      console.error(`\u274c Error generating ${report.title}:`, err.message);
      results.push({ report: report.title, error: err.message, status: 'FAIL' });
    }
  }

  console.log('\n' + '='.repeat(60));
  console.log('  RESULTS');
  console.log('='.repeat(60));
  results.forEach(r => {
    console.log(`  ${r.status === 'OK' ? '\u2705' : '\u274c'} ${r.report}`);
    if (r.path) console.log(`     ${r.path}`);
    if (r.error) console.log(`     Error: ${r.error}`);
  });
  console.log('='.repeat(60));
}

main().catch(err => {
  console.error('Fatal error:', err);
  process.exit(1);
});
