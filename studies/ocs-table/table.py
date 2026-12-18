"""Build an OCS ILBM table fixture. Run with Python 3 and Pillow."""
from PIL import Image, ImageDraw
from struct import pack
from pathlib import Path

# Four bits per channel. Indices shared by table, typography and card tiles.
colors = '112 123 145 166 288 4ba 9ed eda ffe c34 f86 742 b73 eb5 fe9 446'.split()
palette = bytes(int(c,16)*17 for word in colors for c in word)
image = Image.new('P',(320,200),0)
image.putpalette(palette)
draw = ImageDraw.Draw(image)
box = draw.rectangle
line = draw.line
dot = draw.point
# Five rows of three pixels. Use wider spacing on the raised cards.
glyphs = dict(zip("0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ+.-",(
 "75557 26227 71747 71717 55711 74717 74757 71222 75757 75717 "
 "25755 65656 74447 65556 74647 74644 74557 55755 72227 11152 55655 44447 57555 "
 "57775 75557 75744 75573 65655 74717 72222 55557 55552 55575 55255 55222 71247 02720 00002 00700").split()))
def text(x,y,s,ink,scale=1):
    for i,c in enumerate(s):
        for j,b in enumerate(glyphs.get(c,'00000')):
            for k in range(3):
                if int(b)&(4>>k):
                    u,v=x+(4*i+k)*scale,y+j*scale
                    box((u,v,u+scale-1,v+scale-1),ink)

def pip(x,y,s,scale=1):
    mask={'H':[54,127,127,62,28,8,0],'D':[8,28,62,127,62,28,8],
          'C':[28,28,8,127,119,8,28],'S':[8,28,62,127,119,8,28]}[s]
    for j,b in enumerate(mask):
        for k in range(7):
            if b&(64>>k):
                u,v=x+k*scale,y+j*scale
                box((u,v,u+scale-1,v+scale-1),9 if s in 'HD' else 0)

def card(x,y,rank=None,s=None):
    draw.rounded_rectangle((x+1,y+2,x+34,y+48),3,0)
    draw.rounded_rectangle((x,y,x+33,y+46),3,7,0)
    draw.rounded_rectangle((x+1,y+1,x+32,y+44),2,8)
    if not rank:
        box((x+3,y+3,x+30,y+42),2,12)
        for a in range(5,29):
            for b in range(5,41):
                if (a+b)%6==0 or (a-b)%6==0:dot((x+a,y+b),4)
        for d,c in [(12,13),(10,0)]:
            draw.polygon([(x+16,y+23-d),(x+16+d,y+23),(x+16,y+23+d),(x+16-d,y+23)],c)
        text(x+14,y+18,'R',14,2)
        return
    col=9 if s in 'HD' else 0
    text(x+4,y+4,rank,col,2)
    pip(x+4,y+16,s)
    if rank=='2':
        pip(x+15,y+4,s,2);pip(x+15,y+19,s,2)
    elif rank.isdigit():
        n = int(rank)
        for cx in (14,23):
            for cy in {3:[6,25],4:[6,25],5:[6,25],8:[3,11,19,27],9:[3,11,19,27]}[n]:
                if n != 3:
                    pip(x+cx,y+cy,s)
        if n==3:
            for cy in (5,15,25):pip(x+18,y+cy,s)
        elif n==5:pip(x+18,y+15,s)
        elif n==9:pip(x+8,y+27,s)
    else:
        pip(x+15,y+16,s,2)
    text(x+22,y+34,rank,col,2)

# Inlaid edge, alternating weave, opponent plaques and concealed card counts.
for i,c in enumerate([11,12,13,11,0,5,2,3]):
    draw.rounded_rectangle((i,i,319-i,199-i),19-i,c)
for y in range(10,191):
    for x in range(12+y%4,307,4):
        if (x+y*3)%16==0:dot((x,y),2)
for x,name,n in [(18,'NELL',3),(133,'JULES',7),(248,'ADA',1)]:
    draw.rounded_rectangle((x,12,x+53,34),4,1,5)
    text(x+5,17,name,8)
    text(x+5,25,str(n),14)
    for i in range(n):
        box((x+45-3*i,18,x+50-3*i,27),7,0)
        box((x+46-3*i,19,x+49-3*i,26),4)
for x in (84,199):
    for n in range(3):
        u=x+n*10
        line([(u,19),(u+4,23),(u,27)],13,2)
text(18,54,"RACHEL",14,3)
text(19,74,"M U L T I V E R S E",6)
line((19,84,94,84),5)
text(19,91,"CLOCKWISE",8)
card(119,51);card(161,51,'2','H')
draw.rounded_rectangle((218,54,295,96),5,1,13)
text(230,62,"TO YOU",14,2)
text(230,79,"+2",10,2)
text(250,82,"PENDING",8)
text(25,117,"YOUR TURN",14)
text(218,117,"2 SELECTED",14)
for i,code in enumerate("3S 9H 4C 2D 2S 2C 8D 5H AS".split()):
    x=15+32*i
    chosen=i in (3,4)
    y=122 if chosen else 133
    if chosen:
        box((x,y-10,x+28,y-1),13)
        text(x+12,y-8,str(i-2),0)
    card(x,y,*code)
text(41,184,"O P  MOVE     SPACE  SELECT     RETURN  PLAY     D  DRAW",8)

def chunk(tag,data):
    return tag+pack('>I',len(data))+data+b'\0'*(len(data)%2)
header=pack('>HHhhBBBBHBBhh',320,200,0,0,4,0,0,0,0,1,1,320,200)
pixels=image.tobytes()
body=bytes(sum(((pixels[y*320+x+k]>>plane)&1)<<(7-k) for k in range(8))
           for y in range(200) for plane in range(4) for x in range(0,320,8))
assert len(body)==32000
Path('table.iff').write_bytes(chunk(b'FORM',b'ILBM'+chunk(b'BMHD',header)+chunk(b'CMAP',palette)+chunk(b'BODY',body)))
image.resize((960,600),Image.Resampling.NEAREST).save('preview.png')
