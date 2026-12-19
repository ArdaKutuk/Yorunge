using System;
using System.IO;
using System.Linq;
using System.Collections.Generic;
using System.Globalization;
using System.Xml.Serialization;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Threading;

[assembly: System.Reflection.AssemblyVersion("1.2.1.0")]
[assembly: System.Reflection.AssemblyProduct("Yörünge")]

public class Entry {
    public string Day, Text;
    public bool Done, Important;
}
public class Habit {
    public string Name;
    public int Target;
    public List<string> Days = new List<string>();
}
public class Journal {
    public string Day, Notes;
    public int Water, Pages, Minutes, Energy, Mood, Sleep;
}
public class Plan {
    public List<Account> Accounts = new List<Account>();
    public List<Movement> Ledger = new List<Movement>();
    public List<Journey> Trips = new List<Journey>();
    public List<string> Stars = new List<string>();
    public bool Intro = true;
    public List<Entry> Tasks = new List<Entry>();
    public List<Habit> Habits = new List<Habit>();
    public List<Journal> Records = new List<Journal>();
}

public partial class Planner : Window {
    static readonly XmlSerializer Xml = new XmlSerializer(typeof(Plan));
    static readonly CultureInfo Tr = CultureInfo.GetCultureInfo("tr-TR");
    readonly string file;
    Plan plan;
    DateTime date = DateTime.Today;
    int tab;
    readonly StackPanel page = new StackPanel { Margin = new Thickness(28), MaxWidth = 1120 };
    readonly TextBlock clock = new TextBlock();
    readonly DispatcherTimer timer = new DispatcherTimer { Interval = TimeSpan.FromSeconds(1) };
    DateTime finish;
    static Brush ColorOf(string hex) { return (Brush)new BrushConverter().ConvertFromString("#"+hex); }
    static readonly Brush Mint = ColorOf("81EDC2"), Ink = ColorOf("0B1918"), White = ColorOf("ECFAF5");
    static readonly Brush TravelSky=ColorOf("7DCEFF"), TravelNavy=ColorOf("06162E"), TravelPanel=ColorOf("123559");
    Brush Accent {get{return tab==4 ? TravelSky : Mint;}}
    Brush FieldInk {get{return tab==4 ? TravelNavy : Ink;}}
    static TextBlock Label(Panel p, string text, int size, Brush color) {
        var t = new TextBlock { Text=text, Foreground=color, FontSize=size, TextWrapping=TextWrapping.Wrap,
            Margin=new Thickness(5,6,5,6), VerticalAlignment=VerticalAlignment.Center };
        p.Children.Add(t);
        return t;
    }
    static WrapPanel Row(Panel parent) {
        var r = new WrapPanel();
        parent.Children.Add(r);
        return r;
    }
    void ButtonFor(Panel parent, string text, Action action, bool selected=false) {
        var b = new Button { Content=text, Margin=new Thickness(4), Padding=new Thickness(13,7,13,7),
            Background=selected ? Accent : ColorOf(tab==4?"D7ECFF":"DAEBE6"), Foreground=FieldInk, BorderThickness=new Thickness(0),
            Cursor=System.Windows.Input.Cursors.Hand };
        b.Click += delegate { action(); };
        parent.Children.Add(b);
    }
    TextBox Field(Panel p, int width) {
        var box = new TextBox { Width=width, Margin=new Thickness(4), Padding=new Thickness(8),
            Background=FieldInk, Foreground=White, CaretBrush=Accent, BorderBrush=ColorOf(tab==4?"4079A8":"44635F") };
        p.Children.Add(box);
        return box;
    }
    string activeCard;
    Border activeBorder;
    void SelectCard(string key, Border card) {
        if(activeBorder!=null) activeBorder.BorderBrush=Brushes.Transparent;
        activeCard=key;
        activeBorder=card;
        card.BorderBrush=Accent;
    }
    StackPanel Card(Panel parent, string title, string key=null) {
        var p = new StackPanel();
        key=key??title;
        var card=new Border { Child=p, Background=tab==4?TravelPanel:ColorOf("162D2A"), CornerRadius=new CornerRadius(18),
            Padding=new Thickness(15), Margin=new Thickness(0,8,0,8), BorderThickness=new Thickness(2) };
        parent.Children.Add(card);
        card.PreviewMouseLeftButtonDown+=delegate { SelectCard(key,card); };
        card.GotKeyboardFocus+=delegate { SelectCard(key,card); };
        if(activeCard==key) SelectCard(key,card);
        Label(p,title,19,Accent).FontWeight=FontWeights.SemiBold;
        return p;
    }
    static string Key(DateTime d) { return d.ToString("yyyy-MM-dd",CultureInfo.InvariantCulture); }
    Journal Record() {
        var j = plan.Records.FirstOrDefault(x=>x.Day==Key(date));
        if (j==null) { j=new Journal { Day=Key(date) }; plan.Records.Add(j); }
        return j;
    }
    void Save() {
        try {
            using(var f=File.Create(file+".tmp")) Xml.Serialize(f,plan);
            if (File.Exists(file)) File.Replace(file+".tmp",file,file+".bak");
            else File.Move(file+".tmp",file);
        } catch(Exception e) {
            MessageBox.Show("Kaydedilemedi. "+e.Message);
        }
    }
    void UpdateView() { Save(); Draw(); }
    void Jump(DateTime d) { date=d.Date; Draw(); }
    void Draw() {
        activeBorder=null;
        page.Children.Clear();
        var nav=Row(page);
        Label(nav,"◉  Yörünge     ",24,Accent).FontWeight=FontWeights.Bold;
        foreach(var name in new[]{"Gün","Hafta","Yıl","Finans","Seyahat"}) {
            int index=nav.Children.Count-1;
            ButtonFor(nav,tab==index?"✓ "+name:name,delegate { activeCard=null; tab=index; exploring=false; Draw(); ((ScrollViewer)Content).ScrollToTop(); },tab==index);
        }
        var intro=new CheckBox { Content="Açılış animasyonu", Foreground=White, IsChecked=plan.Intro,
            Margin=new Thickness(18,13,0,0) };
        intro.Click+=delegate { plan.Intro=intro.IsChecked==true; Save(); };
        nav.Children.Add(intro);
        Background=FieldInk;
        if(tab==3) { Finance(); return; }
        if(tab==4) { Travel(); return; }
        var bar=Row(page);
        Label(bar,date.ToString("d MMMM yyyy • dddd",Tr),26,White);
        foreach(int step in new[]{-1,1}) {
            int n=step;
            ButtonFor(bar,n<0?"‹":"›",delegate {
                try { Jump(tab==2 ? date.AddYears(n) : date.AddDays(n*(tab==1?7:1))); }
                catch(ArgumentOutOfRangeException) { }
            });
        }
        ButtonFor(bar,"Bugün",delegate { Jump(DateTime.Today); });
        var pick=new DatePicker { SelectedDate=date, Margin=new Thickness(5), VerticalAlignment=VerticalAlignment.Center };
        pick.SelectedDateChanged+=delegate { if(pick.SelectedDate.HasValue) Jump(pick.SelectedDate.Value); };
        bar.Children.Add(pick);
        if(tab==0) Daily();
        Habits();
    }
    void Daily() {
        var tasks=plan.Tasks.Where(t=>t.Day==Key(date)).OrderBy(t=>t.Done).ThenByDescending(t=>t.Important).ToList();
        var p=Card(page,"Günün planı     "+tasks.Count(t=>t.Done)+" / "+tasks.Count,"tasks");
        var row=Row(p);
        var input=Field(row,380);
        input.AcceptsReturn=true;
        input.MaxLines=6;
        input.ToolTip="Satır başına bir görev yaz";
        ButtonFor(row,"Planla",delegate {
            foreach(var line in input.Text.Split('\n')) if(line.Trim().Length>0)
                plan.Tasks.Add(new Entry{ Day=Key(date), Text=line.Trim() });
            UpdateView();
        },true);
        Label(row,"Her satıra bir görev yaz",13,White);
        foreach(var item in tasks) {
            var t=item;
            row=Row(p);
            ButtonFor(row,t.Done?"✓":"○",delegate { t.Done=!t.Done; UpdateView(); },t.Done);
            ButtonFor(row,t.Important?"★":"☆",delegate { t.Important=!t.Important; UpdateView(); },t.Important);
            var title=Label(row,t.Text,16,White);
            title.MaxWidth=460;
            if(t.Done) title.TextDecorations=TextDecorations.Strikethrough;
            ButtonFor(row,"Sil",delegate {
                if(MessageBox.Show("Görev silinsin mi?","Yörünge",MessageBoxButton.YesNo)==MessageBoxResult.Yes) {
                    plan.Tasks.Remove(t); UpdateView();
                }
            });
        }
        var j=Record();
        p=Card(page,"Günlük takip");
        var stats=Row(p);
        Counter(stats,"Su • bardak",j.Water,100,x=>j.Water=x);
        Counter(stats,"Kitap • sayfa",j.Pages,9999,x=>j.Pages=x);
        Counter(stats,"Uyku • saat",j.Sleep,24,x=>j.Sleep=x);
        Counter(stats,"Enerji",j.Energy,5,x=>j.Energy=x);
        Counter(stats,"Ruh hâli",j.Mood,5,x=>j.Mood=x);
        row=Row(p);
        Label(row,"Odak   "+j.Minutes+" dk",16,Mint);
        ButtonFor(row,timer.IsEnabled?"Durdur":"25 dk başlat",delegate {
            if(timer.IsEnabled) timer.Stop();
            else { finish=DateTime.UtcNow.AddMinutes(25); timer.Start(); }
            Draw();
        });
        var parent=clock.Parent as Panel;
        if(parent!=null) parent.Children.Remove(clock);
        clock.Foreground=Mint; clock.VerticalAlignment=VerticalAlignment.Center;
        clock.Text=timer.IsEnabled ? Remaining() : "";
        row.Children.Add(clock);
        var notes=Field(Card(page,"Notlar"),500);
        notes.Width=double.NaN;
        notes.TextWrapping=TextWrapping.Wrap; notes.AcceptsReturn=true; notes.MinHeight=65;
        notes.Text=j.Notes;
        notes.TextChanged+=delegate { j.Notes=notes.Text; Save(); };
    }
    void Counter(Panel p,string title,int value,int max,Action<int> set) {
        var r=Row(p);
        ButtonFor(r,"−",delegate { set(Math.Max(0,value-1)); UpdateView(); });
        Label(r,title+"  "+value,14,White);
        ButtonFor(r,"+",delegate { set(Math.Min(max,value+1)); UpdateView(); });
    }
    void Habits() {
        var monday=date.AddDays(-(((int)date.DayOfWeek+6)%7));
        var p=Card(page,tab==2?"Yıllık hedefler":"Alışkanlıklar");
        var row=Row(p);
        var name=Field(row,240);
        Label(row,"Yıllık hedef (gün)",14,White);
        var target=Field(row,60); target.Text="100";
        ButtonFor(row,"Ekle",delegate {
            int n;
            if(name.Text.Trim()=="" || !int.TryParse(target.Text,out n) || n<1 || n>366) {
                MessageBox.Show("Bir ad ve 1–366 arasında bir hedef yaz."); return;
            }
            plan.Habits.Add(new Habit { Name=name.Text.Trim(),Target=n }); UpdateView();
        },true);
        foreach(var entry in plan.Habits) {
            var h=entry;
            row=Row(p);
            Label(row,h.Name,17,White).MaxWidth=210;
            for(int i=0;i<(tab==2?0:tab==1?7:1);i++) {
                var d=tab==0?date:monday.AddDays(i);
                var key=Key(d);
                var done=h.Days.Contains(key);
                ButtonFor(row,(done?"✓ ":"")+d.ToString("ddd d",Tr),delegate {
                    if(done) h.Days.Remove(key); else h.Days.Add(key);
                    UpdateView();
                },done);
            }
            int count=h.Days.Count(k=>k.StartsWith(Key(date).Substring(0,4)));
            Label(row,count+" / "+h.Target+" gün",15,Mint);
            ButtonFor(row,"Sil",delegate {
                if(MessageBox.Show("Alışkanlık ve işaretleri silinsin mi?","Yörünge",MessageBoxButton.YesNo)==MessageBoxResult.Yes) {
                    plan.Habits.Remove(h); UpdateView();
                }
            });
            if(tab==2) p.Children.Add(new ProgressBar{ Maximum=h.Target, Value=count, Height=10, Foreground=Mint });
        }
        if(tab==1) {
            p=Card(page,"Hafta özeti");
            for(int i=0;i<7;i++) {
                var day=monday.AddDays(i);
                var tasks=plan.Tasks.Where(x=>x.Day==Key(day));
                var j=plan.Records.FirstOrDefault(x=>x.Day==Key(day))??new Journal();
                row=Row(p);
                ButtonFor(row,day.ToString("d MMM ddd",Tr),delegate { tab=0; Jump(day); });
                Label(row,string.Format("Görev {0}/{1}   •   Odak {2} dk   •   Enerji {3}/5   •   Ruh hâli {4}/5",tasks.Count(x=>x.Done),tasks.Count(),j.Minutes,j.Energy,j.Mood),15,White);
            }
        }
    }
    string Remaining() { return (finish-DateTime.UtcNow).ToString(@"mm\:ss"); }
    Planner(string path) {
        file=path;
        plan=new Plan();
        if(File.Exists(file)) using(var f=File.OpenRead(file)) plan=(Plan)Xml.Deserialize(f);
        Title="Yörünge"; Width=1080; Height=820; MinWidth=640; MinHeight=460;
        WindowStartupLocation=WindowStartupLocation.CenterScreen;
        Background=Ink; FontFamily=new FontFamily("Segoe UI"); FontSize=15;
        Content=new ScrollViewer { Content=page, VerticalScrollBarVisibility=ScrollBarVisibility.Auto };
        timer.Tick+=delegate {
            if(DateTime.UtcNow<finish) { clock.Text=Remaining(); return; }
            timer.Stop();
            var day=Key(DateTime.Today);
            var j=plan.Records.FirstOrDefault(x=>x.Day==day);
            if(j==null) { j=new Journal{Day=day}; plan.Records.Add(j); }
            j.Minutes+=25; UpdateView(); MessageBox.Show("Odak süresi tamamlandı.");
        };
        Draw();
    }
    void Intro() {
        if(!plan.Intro || !SystemParameters.ClientAreaAnimation) return;
        var original=Content;
        try {
            var path=Path.Combine(Path.GetDirectoryName(file),"Opening.mp4");
            using(var s=typeof(Planner).Assembly.GetManifestResourceStream("Opening"))
            using(var f=File.Create(path)) s.CopyTo(f);
            var movie=new MediaElement{ LoadedBehavior=MediaState.Manual, Stretch=Stretch.Uniform };
            var timeout=new DispatcherTimer{Interval=TimeSpan.FromSeconds(5)};
            Action stop=delegate { timeout.Stop(); Content=original; movie.Close(); };
            movie.MediaEnded+=delegate { stop(); };
            movie.MediaFailed+=delegate { stop(); };
            movie.MouseDown+=delegate { stop(); };
            timeout.Tick+=delegate { stop(); };
            Content=movie; timeout.Start(); movie.Source=new Uri(path); movie.Play();
        } catch { Content=original; }
    }
    [STAThread] public static int Main(string[] args) {
        bool test=args.Contains("--test");
        try {
            var dir=test?Path.Combine(Path.GetTempPath(),Guid.NewGuid().ToString()):Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),"Yorunge");
            Directory.CreateDirectory(dir);
            var file=Path.Combine(dir,"Plan.xml");
            using(var mutex=new System.Threading.Mutex(false,"Local\\YorungePlanner"+(test?"Test":""))) {
                try { if(!mutex.WaitOne(0)) { MessageBox.Show("Yörünge zaten açık."); return 0; } }
                catch(System.Threading.AbandonedMutexException) {}
                var app=new Application();
                var w=new Planner(file);
                if(test) {
                    w.plan.Tasks.Add(new Entry { Day=Key(w.date),Text="Örnek",Done=true });
                    w.plan.Habits.Add(new Habit { Name="Yürü",Target=100 });
                    w.plan.Habits[0].Days.Add(Key(w.date));
                    w.Record().Notes="İyi"; w.UpdateView();
                    w.Show();
                    var first=w.page.Children.OfType<Border>().First();
                    w.SelectCard("tasks",first);
                    w.Draw();
                    if(w.activeBorder==null || w.activeBorder==first || w.activeBorder.BorderBrush!=Mint) return 3;
                    w.TestModules();
                    for(int i=0;i<5;i++) { w.tab=i; w.Draw(); w.UpdateLayout(); }
                    w.Save();
                    var other=new Planner(file);
                    if(other.plan.Trips.Single().Stops.Count!=3 || other.Balance(other.plan.Accounts.First())!=875.50m || !other.plan.Trips.Single().Stops[0].Booked) return 4;
                    if(!other.plan.Tasks.Single().Done || other.Record().Notes!="İyi" || other.plan.Habits.Single().Days.Single()!=Key(w.date)) return 2;
                    w.Close();
                    Directory.Delete(dir,true);
                    return 0;
                }
                w.Intro(); return app.Run(w);
            }
        } catch(Exception e) {
            if(test) File.WriteAllText("Build/test-error.txt",e.ToString());
            else MessageBox.Show("Yörünge açılamadı. "+e.Message);
            return 1;
        }
    }
}
