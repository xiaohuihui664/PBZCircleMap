using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.IO;
using System.Runtime.InteropServices;

static class CircleArt
{
    static readonly Color Ink=Color.FromArgb(23,20,18), Ivory=Color.FromArgb(255,245,219),
        Shell=Color.FromArgb(231,212,181), Red=Color.FromArgb(220,58,36);

    static void Polygon(Graphics g,Color color,params float[] xy)
    {
        PointF[] p=new PointF[xy.Length/2];
        for(int i=0;i<p.Length;i++)p[i]=new PointF(xy[2*i],xy[2*i+1]);
        using(var brush=new SolidBrush(color))g.FillPolygon(brush,p);
    }
    static void Ring(Graphics g)
    {
        g.TranslateTransform(165,165);
        using(var matte=new Pen(Ink,9.7f))g.DrawEllipse(matte,-156.2f,-156.2f,312.4f,312.4f);
        using(var lip=new Pen(Shell,1.95f))g.DrawEllipse(lip,-153.4f,-153.4f,306.8f,306.8f);
        using(var rim=new Pen(Color.FromArgb(206,183,147),1.1f))g.DrawEllipse(rim,-160f,-160f,320f,320f);
        for(int i=0;i<4;i++)
        {
            Polygon(g,Ink,-6.1f,-159.9f,0,-146.9f,6.1f,-159.9f);
            Polygon(g,Ivory,-4.9f,-160f,0,-149f,4.9f,-160f);
            g.RotateTransform(90);
        }
    }
    static void Arrow(Graphics g)
    {
        Polygon(g,Color.FromArgb(10,9,8),20,0.8f,34.6f,36.5f,20,29.5f,5.4f,36.5f);
        Polygon(g,Color.FromArgb(255,254,235),20,6f,30.6f,32.3f,20,27.2f,9.4f,32.3f);
    }
    static void Bell(Graphics g)
    {
        using(var dark=new SolidBrush(Ink))
        using(var light=new SolidBrush(Ivory))
        using(var knot=new SolidBrush(Red))
        {
            // Bronze crown and suspension loop.
            g.FillEllipse(dark,33,2,30,31);
            g.FillEllipse(light,38,7,20,20);
            g.FillEllipse(dark,43,12,10,10);
            // Silk fringe, bound at the mouth of the bell.
            Polygon(g,Ink,38,54,58,54,61,71,69,85,52,94,48,91,44,94,27,85,35,71);
            Polygon(g,Red,43,65,53,65,62,83,52,88,48,80,44,88,34,83);
            // Cast silhouette, flared feet and raised horizontal bands.
            using(var path=new GraphicsPath())
            {
                path.AddBezier(12,62,31,51,10,17,48,17);
                path.AddBezier(48,17,86,17,65,51,84,62);
                path.AddLine(84,62,84,69);
                path.AddLine(84,69,12,69);
                path.CloseFigure();
                g.FillPath(dark,path);
            }
            using(var path=new GraphicsPath())
            {
                path.AddBezier(25,57,36,47,21,23,48,23);
                path.AddBezier(48,23,75,23,60,47,71,57);
                path.CloseFigure();
                g.FillPath(light,path);
            }
            g.FillRectangle(dark,27,33,42,4);
            g.FillRectangle(dark,25,49,46,4);
            Polygon(g,Shell,22,59,74,59,79,64,17,64);
            g.FillEllipse(dark,38,57,20,20);
            g.FillEllipse(knot,42,61,12,12);
        }
    }
    // Area downsampling in premultiplied space, followed by straight-alpha PNG encoding.
    static Bitmap Sprite(int size,float units,Action<Graphics> paint)
    {
        const int factor=4;
        int n=size*factor;
        using(var hi=new Bitmap(n,n,PixelFormat.Format32bppPArgb))
        {
            using(var g=Graphics.FromImage(hi))
            {
                g.Clear(Color.Transparent);
                g.SmoothingMode=SmoothingMode.AntiAlias;
                g.PixelOffsetMode=PixelOffsetMode.Half;
                g.ScaleTransform(n/units,n/units);
                paint(g);
            }
            byte[] bytes=new byte[n*n*4];
            var bits=hi.LockBits(new Rectangle(0,0,n,n),ImageLockMode.ReadOnly,PixelFormat.Format32bppPArgb);
            Marshal.Copy(bits.Scan0,bytes,0,bytes.Length);
            hi.UnlockBits(bits);
            Bitmap lo=new Bitmap(size,size,PixelFormat.Format32bppArgb);
            for(int y=0;y<size;y++)
            for(int x=0;x<size;x++)
            {
                int b=0,g=0,r=0,a=0;
                for(int j=0;j<factor;j++)
                for(int i=0;i<factor;i++)
                {
                    int k=4*((y*factor+j)*n+x*factor+i);
                    b+=bytes[k]; g+=bytes[k+1]; r+=bytes[k+2]; a+=bytes[k+3];
                }
                if(a>0)
                    lo.SetPixel(x,y,Color.FromArgb((a+8)/16,Math.Min(255,(r*255+a/2)/a),Math.Min(255,(g*255+a/2)/a),Math.Min(255,(b*255+a/2)/a)));
            }
            return lo;
        }
    }
    static void Require(bool ok,string label){if(!ok)throw new Exception(label);}
    static void Save(Bitmap b,string name)
    {
        for(int i=0;i<b.Width;i++)
        {
            int end=b.Width-1;
            Require((b.GetPixel(i,0).A|b.GetPixel(i,end).A|b.GetPixel(0,i).A|b.GetPixel(end,i).A)==0,name+" touches edge");
        }
        b.Save(Path.Combine("outputs/PBZ-Circle-A/PBZCircleMap/art",name+".png"),ImageFormat.Png);
    }
    public static void Main()
    {
        using(var ring=Sprite(660,330,Ring))
        using(var bell=Sprite(96,96,Bell))
        using(var arrow=Sprite(120,40,Arrow))
        {
            for(int y=0;y<660;y++)for(int x=0;x<660;x++)
            {
                double radius=Math.Sqrt((x-329.5)*(x-329.5)+(y-329.5)*(y-329.5))*0.5;
                if(radius>=152 && radius<=160)Require(ring.GetPixel(x,y).A==255,"ring matte gap");
                if(radius<146 || radius>162)Require(ring.GetPixel(x,y).A==0,"ring leak");
            }
            Require(arrow.GetPixel(60,28).A==255&&arrow.GetPixel(60,100).A==0,"arrow orientation");
            Require(bell.GetPixel(48,66).R>190 && bell.GetPixel(48,66).G<100,"tassel");
            Save(ring,"ring"); Save(arrow,"arrow"); Save(bell,"bell");
            using(var proof=new Bitmap(380,380))
            using(var g=Graphics.FromImage(proof))
            using(var bg=new SolidBrush(Color.FromArgb(60,72,61)))
            {
                g.Clear(Color.FromArgb(34,27,25));
                g.InterpolationMode=InterpolationMode.HighQualityBicubic;
                g.PixelOffsetMode=PixelOffsetMode.Half;
                g.FillEllipse(bg,35,35,310,310);
                g.DrawImage(ring,25,25,330,330);
                g.DrawImage(bell,128,102,26,26);
                g.DrawImage(bell,246,198,26,26);
                g.TranslateTransform(190,190);g.RotateTransform(29);
                g.DrawImage(arrow,-20,-20,40,40);
                proof.Save("work/art/proof.png",ImageFormat.Png);
            }
            Console.WriteLine("PASS");
        }
    }
}
