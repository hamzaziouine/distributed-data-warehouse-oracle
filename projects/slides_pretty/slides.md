---
title: "Plateforme Cloud Data Warehousing Distribuée"
subtitle: "Cloud Data Warehousing - 25 min"
author:
    - Hamza Ziouine
    - Mohamed Nacir
    - Nour El Houda Taroujena
date: "Mai 2026 - UIR ESIN 4A"
---

# Slide 1 : Problème métier

<div class="stat-grid">
  <div class="stat-card"><div class="stat-num">3</div><div class="stat-lbl">zones géographiques</div></div>
  <div class="stat-card"><div class="stat-num">918 K</div><div class="stat-lbl">ventes historiques (SH)</div></div>
  <div class="stat-card"><div class="stat-num">107</div><div class="stat-lbl">employés (HR)</div></div>
  <div class="stat-card"><div class="stat-num">319</div><div class="stat-lbl">clients (OE)</div></div>
</div>

<div class="problem-block">
<p class="problem-lead">Une <strong>entreprise internationale</strong> doit consolider ses données commerciales et RH sur trois zones — sans violer la <strong>souveraineté des données salariales</strong>. Trois questions structurent le projet&nbsp;:</p>
<div class="q-row">
  <div class="q-pill"><span class="q-num">1</span> <strong>Fragmenter</strong> les données par région (OE horizontal, HR hybride)</div>
  <div class="q-pill"><span class="q-num">2</span> <strong>Centraliser</strong> sans rapatrier les salaires hors PDB1</div>
  <div class="q-pill"><span class="q-num">3</span> <strong>Servir</strong> les KPIs décisionnels temps quasi-réel</div>
</div>
</div>

<div class="bottom-strip">
  <div class="strip-item"><strong>Sources Oracle Sample</strong> HR (employés) · OE (clients/commandes) · SH (ventes historiques 918 843 lignes)</div>
  <div class="strip-item"><strong>Contrainte</strong> SALARY et COMMISSION_PCT ne quittent jamais PDB1 — souveraineté physique, pas juste autorisation</div>
</div>

# Slide 2 : Architecture globale (CDB + 3 PDBs + DB Links)

<div class="arch-diagram">
  <div class="arch-row">
    <div class="arch-node node-trusted">
      <div class="node-label">CDB Container</div>
      <div class="node-title">FREE (Oracle 23ai Free Multitenant)</div>
      <div class="node-sub">Docker · gvenzl/oracle-free:23-slim-faststart</div>
    </div>
  </div>
  <div class="arch-down">↓ 3 PDBs (Pluggable Databases)</div>
  <div class="arch-row">
    <div class="arch-node node-source"><div class="node-label">PDB1 (Centrale)</div><div class="node-title">Schémas sources + Consolidation</div><div class="node-sub">HR · OE · SH · HR_AMER · OE_US · DW_CENTRAL</div></div>
    <div class="arch-arrow">↔</div>
    <div class="arch-node node-raw"><div class="node-label">PDB2 (EMEA)</div><div class="node-title">HR_EMEA · OE_EU</div><div class="node-sub"><strong>PAS de SALARY</strong> · pas de COMMISSION_PCT</div></div>
    <div class="arch-arrow">↔</div>
    <div class="arch-node node-views"><div class="node-label">PDB3 (APAC)</div><div class="node-title">HR_APAC · OE_AS</div><div class="node-sub"><strong>PAS de SALARY</strong> · validation à vide</div></div>
  </div>
  <div class="arch-down">↓ Consolidation centrale dans PDB1</div>
  <div class="arch-row">
    <div class="arch-node node-spark"><div class="node-label">Vues globales</div><div class="node-title">6 vues UNION ALL cross-PDB</div><div class="node-sub">via DB Links bidirectionnels</div></div>
    <div class="arch-arrow">+</div>
    <div class="arch-node node-ml"><div class="node-label">Matérialisation</div><div class="node-title">6 MVs · 13 jobs scheduler</div><div class="node-sub">REFRESH COMPLETE · DBMS_SCHEDULER</div></div>
    <div class="arch-arrow">+</div>
    <div class="arch-node node-trusted"><div class="node-label">KPIs métier</div><div class="node-title">17 vues KPI</div><div class="node-sub">décisionnels temps quasi-réel</div></div>
  </div>
</div>

# Slide 3 : Stack technique

<div class="choice-grid">
  <div class="choice-card"><div class="choice-icon">1</div><div class="choice-title">Oracle 23ai Free</div><div class="choice-body">Édition gratuite officielle · multi-tenant complet · DBMS_SCHEDULER · MVs avec DB Links · limite 12 GB user data (largement suffisant).</div></div>
  <div class="choice-card"><div class="choice-icon">2</div><div class="choice-title">Docker · gvenzl/oracle-free</div><div class="choice-body">Conteneur <code>23-slim-faststart</code> · boot en 5 min · empreinte minimale · reproductible sur n'importe quelle machine.</div></div>
  <div class="choice-card"><div class="choice-icon">3</div><div class="choice-title">Multitenant : CDB + PDBs</div><div class="choice-body">1 CDB <code>FREE</code> · 3 PDBs <code>PDB1/PDB2/PDB3</code> · isolation physique par PDB · DB Links pour le maillage.</div></div>
  <div class="choice-card"><div class="choice-icon">4</div><div class="choice-title">Oracle Sample Schemas</div><div class="choice-body">HR · OE · SH installés dans PDB1 · servent de sources pour les fragments régionaux · données représentatives.</div></div>
</div>

<div class="summary-box">
<strong>Résultat technique</strong> 33 scripts SQL exécutés sans aucune erreur ORA · 6 vues matérialisées rafraîchies automatiquement · 13 jobs scheduler · 17 indicateurs KPI · architecture défendable comme prototype industrialisable.
</div>

# Slide 4 : Sources de données (Oracle Sample Schemas)

<div class="chart-wrap">
<div class="chart-title">Volumes par schéma source — Oracle Sample (installés dans PDB1)</div>
<div class="bar-chart">
  <div class="bar-row"><div class="bar-label">SH · Sales History (faits)</div><div class="bar-track"><div class="bar-fill bar-best" style="width:100%">918 843 lignes</div></div><div class="bar-tag tag-best">analytique</div></div>
  <div class="bar-row"><div class="bar-label">OE · Order Entry (commandes)</div><div class="bar-track"><div class="bar-fill bar-good" style="width:0.5%">665</div></div><div class="bar-tag tag-good">OLTP</div></div>
  <div class="bar-row"><div class="bar-label">OE · clients</div><div class="bar-track"><div class="bar-fill bar-good" style="width:0.2%">319</div></div><div class="bar-tag tag-good">OLTP</div></div>
  <div class="bar-row"><div class="bar-label">HR · employés</div><div class="bar-track"><div class="bar-fill bar-mid" style="width:0.1%">107</div></div><div class="bar-tag tag-ref">référence</div></div>
</div>
</div>

<div class="three-col">
  <div class="insight-col"><strong>SH</strong> alimente l'analytique <strong>OLAP</strong> — agrégations historiques pondérées sur 918k ventes.</div>
  <div class="insight-col"><strong>OE</strong> alimente l'<strong>OLTP fragmenté</strong> — clients fractionnés par <code>region_id</code> en 3 PDBs.</div>
  <div class="insight-col"><strong>HR</strong> alimente la <strong>fragmentation hybride</strong> — H par région + V sur SALARY/COMMISSION_PCT.</div>
</div>

# Slide 5 : Fragmentation OE — horizontale par région

<div class="chart-wrap">
<div class="chart-title">319 clients OE fractionnés par <code>region_id</code> → 3 fragments régionaux</div>
<div class="bar-chart">
  <div class="bar-row"><div class="bar-label">OE_US (région 20 Americas)</div><div class="bar-track"><div class="bar-fill bar-best" style="width:100%">184 clients</div></div><div class="bar-tag tag-best">58 %</div></div>
  <div class="bar-row"><div class="bar-label">OE_EU (régions 10 + 50 EMEA)</div><div class="bar-track"><div class="bar-fill bar-good" style="width:41%">75 clients</div></div><div class="bar-tag tag-good">24 %</div></div>
  <div class="bar-row"><div class="bar-label">OE_AS (région 30 Asia)</div><div class="bar-track"><div class="bar-fill bar-mid" style="width:32%">58 clients</div></div><div class="bar-tag tag-good">18 %</div></div>
  <div class="bar-row"><div class="bar-label">Hors périmètre (région 40)</div><div class="bar-track"><div class="bar-fill bar-warn" style="width:4%">2 TH</div></div><div class="bar-tag tag-ref">FAIL</div></div>
</div>
<div class="chart-foot">317 / 319 fragmentés — les 2 clients thaïlandais en région 40 sont <strong>documentés</strong> comme hors périmètre des 3 fragments cibles (FAIL TEST 1.1 du script 12, voir §5.9).</div>
</div>

<div class="two-col-foot">
  <div><strong>CA OE</strong> 3 668 054,70 $ <strong>100 % Americas</strong> — toutes les commandes du dataset Oracle Sample appartiennent à des clients US (TEST 5.1).</div>
  <div><strong>Réplication par DB Link</strong> les <code>INSERT INTO OE_xx@link_pdbx SELECT...</code> peuplent chaque fragment à partir de PDB1.</div>
</div>

# Slide 6 : Fragmentation HR — hybride (horizontale + verticale)

<div class="split-content">
<div class="split-left">
<div class="step-list">
  <div class="step"><span class="step-n">H</span> <strong>Horizontale</strong> par <code>region_id</code> via JOIN <code>departments → locations → countries</code></div>
  <div class="step"><span class="step-n">V</span> <strong>Verticale</strong> : <code>SALARY</code> et <code>COMMISSION_PCT</code> <strong>physiquement absents</strong> de PDB2/PDB3</div>
  <div class="step"><span class="step-n">⚠</span> Souveraineté <strong>physique</strong>, pas juste autorisation — un DROP ROLE ne révèle aucun salaire</div>
  <div class="step"><span class="step-n">📋</span> Employé #178 (Kimberely Grant) a <code>dept_id = NULL</code> → impossible d'affecter à une région → FAIL TEST 2.1 documenté</div>
</div>
</div>
<div class="split-right">
<div class="chart-title">107 employés HR fragmentés H + V</div>
<div class="bar-chart bar-chart-large">
  <div class="bar-row"><div class="bar-label">HR_AMER</div><div class="bar-track"><div class="bar-fill bar-best" style="width:90%">71</div></div></div>
  <div class="bar-row"><div class="bar-label">HR_EMEA</div><div class="bar-track"><div class="bar-fill bar-good" style="width:48%">36</div></div></div>
  <div class="bar-row"><div class="bar-label">HR_APAC</div><div class="bar-track"><div class="bar-fill bar-mid" style="width:8%">0</div></div></div>
</div>
<div class="callout-bubble"><strong>106 / 107</strong> — l'absence d'employé APAC valide la robustesse du pipeline à fragment vide.</div>
</div>
</div>

# Slide 7 : Consolidation — DW_CENTRAL dans PDB1

<div class="pipeline-flow">
  <div class="pipe-stage"><div class="pipe-num">1</div><div class="pipe-title">PDB2 → PDB1</div><div class="pipe-sub">link_pdb2</div></div>
  <div class="pipe-arrow">→</div>
  <div class="pipe-stage"><div class="pipe-num">2</div><div class="pipe-title">PDB3 → PDB1</div><div class="pipe-sub">link_pdb3</div></div>
  <div class="pipe-arrow">→</div>
  <div class="pipe-stage"><div class="pipe-num">3</div><div class="pipe-title">UNION ALL</div><div class="pipe-sub">6 vues globales</div></div>
  <div class="pipe-arrow">→</div>
  <div class="pipe-stage"><div class="pipe-num">4</div><div class="pipe-title">REFRESH COMPLETE</div><div class="pipe-sub">6 MVs · DBMS_SCHEDULER</div></div>
  <div class="pipe-arrow">→</div>
  <div class="pipe-stage pipe-final"><div class="pipe-num">5</div><div class="pipe-title">17 KPIs</div><div class="pipe-sub">décisionnels</div></div>
</div>

<div class="feature-grid">
  <div class="feat-cat"><span class="feat-tag tag-time">Vues globales</span> 6 vues UNION ALL agrègent les fragments régionaux côté PDB1 — couche logique sans rapatriement matériel</div>
  <div class="feat-cat"><span class="feat-tag tag-build">Vues matérialisées</span> 6 MVs persistent les agrégations coûteuses — REFRESH COMPLETE requis car FAST inhibe QUERY REWRITE sur DB Links (doc Oracle DWHSG)</div>
  <div class="feat-cat"><span class="feat-tag tag-meteo">Scheduler</span> 13 jobs DBMS_SCHEDULER orchestrent le rafraîchissement nocturne — production-grade automation</div>
</div>

# Slide 8 : Sécurité et souveraineté — les choix

<div class="choice-grid">
  <div class="choice-card"><div class="choice-icon">✓</div><div class="choice-title">Souveraineté physique</div><div class="choice-body">SALARY et COMMISSION_PCT <strong>n'existent pas</strong> dans les tables PDB2/PDB3 — pas de DROP ROLE qui les ferait apparaître. Garantie par schéma, pas par droits.</div></div>
  <div class="choice-card"><div class="choice-icon">✓</div><div class="choice-title">Masking SALARY</div><div class="choice-body">Les vues HR_EMEA / HR_APAC ne <strong>SELECT</strong> jamais ces colonnes depuis HR.EMPLOYEES — couche métier propre côté lecture.</div></div>
  <div class="choice-card"><div class="choice-icon">⚠</div><div class="choice-title">Limite assumée : DB Links PUBLIC</div><div class="choice-body">Nos liens sont PUBLIC + authentifiés SYSTEM. Un user de PDB2 peut interroger <code>HR.EMPLOYEES@link_pdb1</code> et voir les salaires. Documenté §9.1.</div></div>
  <div class="choice-card"><div class="choice-icon">⚠</div><div class="choice-title">SELECT ANY TABLE accordé</div><div class="choice-body">10 utilisateurs sur 12 ont SELECT ANY TABLE — rompt le principe du moindre privilège. Roadmap §9.4 : liens privés par utilisateur, comptes lecteurs scopés.</div></div>
</div>

# Slide 9 : Résultats — 33 scripts sans erreur ORA, tests 16 PASS / 7 FAIL

<div class="results-grid">
<div class="metric-block">
<div class="metric-title">Scripts exécutés (mini-projets + final)</div>
<div class="bar-chart bar-chart-tight">
  <div class="bar-row"><div class="bar-label-sm">MP1</div><div class="bar-track"><div class="bar-fill bar-lr" style="width:64%">9 / 9 PASS</div></div></div>
  <div class="bar-row"><div class="bar-label-sm">MP2</div><div class="bar-track"><div class="bar-fill bar-rf" style="width:71%">10 / 10 PASS</div></div></div>
  <div class="bar-row"><div class="bar-label-sm">Final</div><div class="bar-track"><div class="bar-fill bar-best" style="width:100%">14 / 14 PASS ★</div></div></div>
</div>
</div>
<div class="metric-block">
<div class="metric-title">Tests fonctionnels (script 12)</div>
<div class="bar-chart bar-chart-tight">
  <div class="bar-row"><div class="bar-label-sm">PASS</div><div class="bar-track"><div class="bar-fill bar-best" style="width:70%">16</div></div></div>
  <div class="bar-row"><div class="bar-label-sm">FAIL doc</div><div class="bar-track"><div class="bar-fill bar-mid" style="width:30%">7</div></div></div>
</div>
</div>
<div class="metric-block">
<div class="metric-title">Artefacts produits</div>
<div class="bar-chart bar-chart-tight">
  <div class="bar-row"><div class="bar-label-sm">Vues globales</div><div class="bar-track"><div class="bar-fill bar-lr" style="width:35%">6</div></div></div>
  <div class="bar-row"><div class="bar-label-sm">MVs</div><div class="bar-track"><div class="bar-fill bar-rf" style="width:35%">6</div></div></div>
  <div class="bar-row"><div class="bar-label-sm">Jobs scheduler</div><div class="bar-track"><div class="bar-fill bar-best" style="width:76%">13</div></div></div>
  <div class="bar-row"><div class="bar-label-sm">KPIs</div><div class="bar-track"><div class="bar-fill bar-best" style="width:100%">17</div></div></div>
</div>
</div>
</div>

<div class="result-foot">
<strong>33 scripts SQL · 0 erreur ORA · 16 PASS + 7 FAIL documentés</strong> — les 7 FAIL sont des <em>réalités de données</em> (clients hors région, employé sans département) explicitement nommées §5.9. Le système détecte les écarts au lieu de les masquer.
</div>

<div class="two-col-foot">
  <div><strong>CA OE</strong> 3 668 054,70 $ · 100 % Americas (TEST 5.1 FAIL « volontaire »)</div>
  <div><strong>SH</strong> 918 843 ventes historiques pondérées dans les KPIs analytiques</div>
</div>

# Slide 10 : Analyse critique — §9 du rapport (limites assumées)

<div class="roadmap">
  <div class="rm-card rm-high"><div class="rm-num">1</div><div class="rm-title">SPOF sur PDB1</div><div class="rm-body">Toutes les vues consolidées + KPIs résident dans PDB1 — point unique de défaillance.</div><div class="rm-impact">Mitigation : <strong>Data Guard sur PDB1</strong></div></div>
  <div class="rm-card rm-high"><div class="rm-num">2</div><div class="rm-title">DB Links PUBLIC</div><div class="rm-body">SALARY accessible depuis PDB2 via <code>HR.EMPLOYEES@link_pdb1</code> — annule le masking.</div><div class="rm-impact">Mitigation : <strong>liens privés + scopés</strong></div></div>
  <div class="rm-card rm-med"><div class="rm-num">3</div><div class="rm-title">SELECT ANY TABLE</div><div class="rm-body">10 / 12 utilisateurs ont ce privilège — rompt least-privilege.</div><div class="rm-impact">Mitigation : <strong>roles métier</strong></div></div>
  <div class="rm-card rm-med"><div class="rm-num">4</div><div class="rm-title">REFRESH COMPLETE</div><div class="rm-body">FAST inhibe QUERY REWRITE sur tables distantes via DB Link.</div><div class="rm-impact">Trade-off : <strong>volume vs fraîcheur</strong></div></div>
  <div class="rm-card rm-future"><div class="rm-num">5</div><div class="rm-title">Scalabilité 4e région</div><div class="rm-body">Maillage DB Link quadratique · 6 vues + 17 KPIs à étendre · UNION ALL → partitions distribuées.</div><div class="rm-impact">Roadmap : <strong>§9.4</strong></div></div>
</div>

<div class="timeline">
<strong>Conclusion</strong>&nbsp;&nbsp;Plateforme défendable comme <strong>prototype industrialisable</strong><span class="sep">·</span>les limites sont nommées explicitement §9<span class="sep">·</span>la roadmap d'amélioration est claire — Data Guard, liens privés, partitions distribuées
</div>

<div class="closing">Merci pour votre attention &mdash; nous sommes prêts pour vos questions.</div>
