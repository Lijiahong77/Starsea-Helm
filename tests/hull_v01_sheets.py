from pathlib import Path
from PIL import Image, ImageDraw, ImageChops
p = Path(__file__).resolve().parents[1]/'evidence/hull_v01'
def sheet(name,rows):
    w,h=384,216
    out=Image.new('RGB',(max(map(len,rows))*w,len(rows)*(h+20)),(12,22,34)); d=ImageDraw.Draw(out)
    for j,row in enumerate(rows):
        for i,k in enumerate(row):
            im=Image.open(p/(k+'.png')).convert('RGB').resize((w,h),Image.Resampling.LANCZOS);xy=(i*w,j*(h+20));out.paste(im,(xy[0],xy[1]+20));d.text((xy[0]+6,xy[1]+3),k,fill='white')
    out.save(p/(name+'.webp'),quality=92)
for label,keys in [('view_front',['level','up','down']),('view_side',['left','right']),('view_limits',['zenith','floor'])]:
    sheet(label,[[a+'_'+k for a in ['raw','no_windshield','cabin_only']] for k in keys])
sheet('fit',[['external_authored','external_with_cabin'],['registered_top','whitebox_socket_guns']]);sheet('decor',[['decor_on','decor_off'],['inner_panes_only','neither_pane']])
def diff(a,b):
    v=ImageChops.difference(Image.open(p/(a+'.png')).convert('RGB'),Image.open(p/(b+'.png')).convert('RGB')); bands=v.split();count=sum(ImageChops.lighter(ImageChops.lighter(bands[0],bands[1]),bands[2]).histogram()[9:]);return f'{100*count/(v.width*v.height):.2f}%'
for k in ['level','up','down','left','right','zenith','floor']: print(k,'glass',diff('raw_'+k,'no_windshield_'+k),'raw vs cabin',diff('raw_'+k,'cabin_only_'+k))
print('decor',diff('decor_on','decor_off'),'inner pane effect',diff('inner_panes_only','neither_pane'))
sheet('glass_test', [['raw_level','no_windshield_level'],['two_alpha_outer_first','two_alpha_outer_last']]);sheet('old_screen_test',[['decor_on','only_old_screen_removed'],['decor_off','raw_marker_level']]);
print('old screen only',diff('decor_on','only_old_screen_removed'),'two-alpha order',diff('two_alpha_outer_first','two_alpha_outer_last'))
for k in ['level','up','down','left','right','zenith','floor']:
    a,b=[Image.open(p/(v+'_'+k+'.png')).convert('RGB') for v in ['mask','cabin_only']];print('mask vs cabin exact',k,ImageChops.difference(a,b).getbbox() is None)
