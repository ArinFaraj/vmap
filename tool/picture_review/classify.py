import json
out={l.split('\t')[0] for l in open('/home/user/vmap/tool/render_suite_out_of_scope.tsv') if '\t' in l}
ex={l.split('\t')[0]:l.split('\t')[1] for l in open('/home/user/vmap/tool/render_suite_exceptions.tsv') if '\t' in l and l[0]!='#'}
f={r['id']:r['difference'] for r in json.load(open('suite/results.json')) if not r['ok'] and r['id'] not in out}
G=[('Not drawn at all or by choice (identity, pitch past 90, dash and pattern rules, heatmap under opaque)',lambda i:ex.get(i) in('skip','later')),
('Wrong picture on the globe',lambda i:i in{'projection/globe/heatmap','projection/globe/terrain/heatmap','projection/globe/circle-planet','projection/globe/terrain/circle-planet','projection/globe/image-non-parallelogram','projection/globe/fill-translate','projection/globe/terrain/fill-translate','projection/globe/symbol-height-offset-behind-horizon','projection/globe/symbol-height-offset-tile-retention','projection/globe/fill-planet-pole-top','projection/globe/background-pattern'} or 'antimeridian' in i),
('Raised ground: hillshade light, sky, images, gaps',lambda i:i in{'terrain/dem-cell-centre-hillshade-peak','terrain/fog-sky-blend-globe','terrain/skirts-auto','terrain/image-projective','terrain/image','terrain-shading/default','terrain/rtt-mipmap-minification/pitch-70','terrain/pitched-world','terrain/heatmap','line-layer-opacity/terrain','fill-layer-opacity/terrain'}),
('Text: vertical, missing scripts, sections, kept upright',lambda i:i.startswith(('text-writing-mode','symbol-cross-fade/chinese','text-keep-upright','is-supported-script','text-local','symbol-sort-key','text-arabic')) or i in{'text-field/formatted-grapheme-sections','text-field/formatted-images-vertical','text-field/formatted-vertical-align-vertical-text','regressions/mapbox-gl-native#11729','regressions/mapbox-gl-js#6548','regressions/mapbox-gl-js#5546'}),
('Patterns, gradients and mitres',lambda i:i.startswith(('fill-extrusion-pattern','line-gradient/gradient-step','line-miter-limit/global')) or 'pattern' in i.split('/')[-1]),
('Small shifts of labels and icons',lambda i:i.startswith(('text-','icon-','symbol-','terrain/symbol','terrain/occlusion','projection/globe/text','projection/globe/icon','projection/globe/terrain/icon','projection/globe/terrain/text','sprites'))),
('Edge pixels and shade',lambda i:True)]
left=dict(f)
for n,t in G:
    g=[i for i in left if t(i)]; [left.pop(i) for i in g]
    print(len(g),n,'median %.2f%%'%(sorted(f[i] for i in g)[len(g)//2]*100)); print('   ',', '.join(g) if n[0]!='S' else '')
