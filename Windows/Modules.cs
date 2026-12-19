using System;
using System.IO;
using System.Linq;
using System.Globalization;
using System.Collections.Generic;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Media.Imaging;

public class Account {
    public string Id=Guid.NewGuid().ToString(), Name="", Bank, Kind, Network, Last="";
    public decimal Opening, Limit;
    public int Cut, Due;
    public bool Debt { get { return Kind=="Kredi kartı" || Kind=="Kredi"; } }
    public override string ToString() { return Bank+" · "+Name+(Last==""?"":" •"+Last); }
}
public class Movement {
    public string From, To, Kind, Name="", Category;
    public DateTime Day=DateTime.Today;
    public decimal Amount;
    public bool Paid;
    public bool Bill { get {return Kind=="Ekstre" || Kind=="Kredi taksiti";} }
}
public class Journey {
    public string City="", Country="", Currency="TRY", Notes="", Checklist="";
    public DateTime Start=DateTime.Today, End=DateTime.Today.AddDays(2);
    public int People=1;
    public decimal Budget;
    public List<Stop> Stops=new List<Stop>();
}
public class Stop {
    public string Name="", Kind, Address="", Code="", Notes="";
    public DateTime Day, Departure;
    public decimal Price;
    public bool Done, Paid, Booked, NeedsTicket;
    public bool Ticket {get{return Kind!="Otel" && (Kind!="Gezi" || NeedsTicket);}}
}
public partial class Planner {
    static readonly string[] Banks={"Ziraat Bankası","Halkbank","İş Bankası","VakıfBank","Garanti BBVA","Yapı Kredi","Akbank","DenizBank","TEB","QNB"};
    static string Money(decimal n) {return n.ToString("N2",Tr)+" ₺";}
    static string Stamp(DateTime d) {return d.ToString("d MMM yyyy",Tr);}
    static void Require(bool ok,string message) {if(!ok)throw new ArgumentException(message);}
    static string Required(TextBox box) {var s=box.Text.Trim(); Require(s.Length>0,"Ad yazmalısın.");return s;}
    static decimal Amount(TextBox box) {
        decimal n;
        Require(decimal.TryParse(box.Text.Trim().Replace('.',','),NumberStyles.AllowDecimalPoint,Tr,out n)
            && n>=0 && n<=9999999999999m && Math.Round(n,2)==n,"Geçerli tutar yaz. Örnek 1250,50");
        return n;
    }
    static int Number(TextBox box,int low,int high) {
        int n; Require(int.TryParse(box.Text,out n) && n>=low && n<=high,"Sayı "+low+" ile "+high+" arasında olmalı.");return n;
    }
    TextBox Input(Panel p,string title,object value,bool multi=false) {
        Label(p,title,14,Accent);
        var b=Field(p,384); b.Text=Convert.ToString(value,Tr); b.HorizontalAlignment=HorizontalAlignment.Left;
        if(multi){b.AcceptsReturn=true;b.MinHeight=72;b.TextWrapping=TextWrapping.Wrap;}
        return b;
    }
    ComboBox Choice(Panel p,string title,string[] options,string value) {
        Label(p,title,14,Accent);
        var b=new ComboBox {ItemsSource=options,SelectedIndex=Math.Max(0,Array.IndexOf(options,value)),Padding=new Thickness(6),Margin=new Thickness(4)};
        p.Children.Add(b);return b;
    }
    DatePicker CalendarField(Panel p,string title,DateTime day) {
        Label(p,title,14,Accent);
        var b=new DatePicker{SelectedDate=day,Margin=new Thickness(4),Language=System.Windows.Markup.XmlLanguage.GetLanguage("tr-TR")};
        p.Children.Add(b);return b;
    }
    static DateTime DateOf(DatePicker b) {Require(b.SelectedDate.HasValue,"Tarih seç.");return b.SelectedDate.Value.Date;}
    static CheckBox Check(Panel p,string text,bool value) {
        var b=new CheckBox{Content=text,Foreground=White,IsChecked=value,Margin=new Thickness(6,10,4,4)};
        p.Children.Add(b);return b;
    }
    void Edit(string title,Func<StackPanel,Action> fields) {
        var form=new StackPanel{Margin=new Thickness(20)};
        var dialog=new Window{Owner=this,Title=title,Background=Background,Width=470,Height=Math.Min(735,SystemParameters.WorkArea.Height-24),
            WindowStartupLocation=WindowStartupLocation.CenterOwner,ResizeMode=ResizeMode.NoResize,FontSize=15};
        var layout=new DockPanel(); var actions=new WrapPanel{Margin=new Thickness(14)};
        DockPanel.SetDock(actions,Dock.Bottom);layout.Children.Add(actions);
        layout.Children.Add(new ScrollViewer{Content=form,VerticalScrollBarVisibility=ScrollBarVisibility.Auto});
        dialog.Content=layout;
        var commit=fields(form);
        ButtonFor(actions,"Kaydet",delegate{
            try{commit();dialog.Close();UpdateView();}
            catch(ArgumentException ex){MessageBox.Show(dialog,ex.Message);}
        },true);
        ButtonFor(actions,"Vazgeç",delegate{dialog.Close();});
        dialog.ShowDialog();
    }
    void Delete(string name,Action remove) {
        if(MessageBox.Show(this,name+" silinsin mi?","Yörünge",MessageBoxButton.YesNo)==MessageBoxResult.Yes){remove();UpdateView();}
    }
    void Progress(Panel p,decimal used,decimal total) {
        p.Children.Add(new ProgressBar{Minimum=0,Maximum=1,Value=total>0?(double)Math.Min(1m,Math.Max(0m,used/total)):0,Height=7,Margin=new Thickness(6),Foreground=Accent,Background=FieldInk,BorderThickness=new Thickness(0)});
    }
    decimal Balance(Account a) {
        return (a.Debt?-a.Opening:a.Opening)+plan.Ledger.Where(x=>x.Paid).Sum(x=>
            (x.To==a.Id?x.Amount:0)-(x.From==a.Id?x.Amount:0));
    }
    void AccountDialog(Account old) {
        var a=old??new Account();
        Edit("Hesap ve kart",p=>{
            var bank=Choice(p,"Banka",Banks,a.Bank);
            var name=Input(p,"Hesap adı",a.Name);
            var kind=Choice(p,"Tür",new[]{"Vadesiz","Birikim","Banka kartı","Kredi kartı","Kredi"},a.Kind);
            kind.IsEnabled=old==null || !plan.Ledger.Any(x=>x.From==a.Id || x.To==a.Id);
            var opening=Input(p,"Açılış bakiyesi veya borcu (₺)",a.Opening);
            var limit=Input(p,"Kart limiti veya birikim hedefi (₺)",a.Limit);
            var network=Choice(p,"Kart ağı",new[]{"Yok","TROY","Visa","Mastercard","American Express","Diğer"},a.Network);
            var last=Input(p,"Yalnızca son 4 hane (isteğe bağlı)",a.Last);last.MaxLength=4;
            var cut=Input(p,"Ekstre kesim günü (yoksa 0)",a.Cut);
            var due=Input(p,"Son ödeme günü (yoksa 0)",a.Due);
            return delegate{
                string title=Required(name);
                var value=Amount(opening);var target=Amount(limit);
                int c=Number(cut,0,31),d=Number(due,0,31);
                Require(last.Text=="" || (last.Text.Length==4 && last.Text.All(char.IsDigit)),"Kartın son 4 hanesini gir.");
                a.Name=title;a.Kind=kind.Text;a.Bank=bank.Text;a.Network=network.Text;a.Last=last.Text;
                a.Opening=value;a.Limit=target;a.Cut=c;a.Due=d;
                if(old==null)plan.Accounts.Add(a);
            };
        });
    }
    void MovementDialog(string type,Movement old) {
        var x=old??new Movement{Kind=type,Paid=type!="Ekstre" && type!="Kredi taksiti"};
        var sources=plan.Accounts.Where(a=>!x.Bill || !a.Debt).ToList();
        var targets=plan.Accounts.Where(a=>!x.Bill || a.Kind==(type=="Ekstre"?"Kredi kartı":"Kredi")).ToList();
        bool from=type!="Gelir",to=type!="Gider";
        if((from && sources.Count==0)||(to && targets.Count==0)||(type=="Transfer" && sources.Count<2)){
            MessageBox.Show(x.Bill?"Ödeme için bir nakit hesabı ve ilgili kredi veya kredi kartını ekle.":"Önce işlem için gereken hesapları ekle.");return;
        }
        Edit(type,p=>{
            var name=Input(p,"Açıklama",x.Name);
            var amount=Input(p,"Tutar (₺)",x.Amount);
            var day=CalendarField(p,x.Bill?"Son ödeme":"Tarih",x.Day);
            var category=Choice(p,"Kategori",new[]{"Genel","Ev","Market","Ulaşım","Yeme içme","Seyahat","Maaş","Eğitim","Sağlık","Eğlence"},x.Category);
            Func<List<Account>,string,string,ComboBox> select=(list,id,title)=>{
                var box=Choice(p,title,list.Select(a=>a.ToString()).ToArray(),null);
                box.SelectedIndex=Math.Max(0,list.FindIndex(a=>a.Id==id));return box;
            };
            var src=from?select(sources,x.From,"Kaynak"):null;
            var dst=to?select(targets,x.To,"Hedef"):null;
            var paid=Check(p,x.Bill?"Ödendi":"Gerçekleşti",x.Paid);
            var count=old==null && type=="Kredi taksiti"?Input(p,"Aylık taksit sayısı",1):null;
            return delegate{
                var value=Amount(amount);Require(value>0,"Tutar sıfırdan büyük olmalı.");
                var first=DateOf(day);int n=count==null?1:Number(count,1,360);
                var source=from?sources[src.SelectedIndex].Id:null;var target=to?targets[dst.SelectedIndex].Id:null;
                Require(source!=target,"İki farklı hesap seç.");
                Require(first.Year<=9969 || n==1,"Taksit tarihlerini kontrol et.");
                for(int i=0;i<n;i++){
                    var m=old??new Movement{Kind=type};
                    m.Amount=value;m.Day=first.AddMonths(i);m.Paid=i==0 && paid.IsChecked==true;
                    m.Name=(name.Text.Trim()==""?type:name.Text.Trim())+(n>1?" "+(i+1)+"/"+n:"");
                    m.From=source;m.To=target;m.Category=category.Text;
                    if(old==null)plan.Ledger.Add(m);
                }
            };
        });
    }
    DateTime period=DateTime.Today;
    void Finance(){
        var bar=Row(page);Label(bar,"Finans",28,White);
        ButtonFor(bar,"+ Hesap / kart",delegate{AccountDialog(null);},true);
        foreach(var item in new[]{"Gelir","Gider","Transfer","Ekstre","Kredi taksiti"}){
            string kind=item;ButtonFor(bar,"+ "+kind,delegate{MovementDialog(kind,null);});
        }
        var summary=Card(page,"Net varlık   ·   "+Money(plan.Accounts.Sum(a=>Balance(a))));
        var month=Row(summary);
        ButtonFor(month,"‹",delegate{if(period.Year>1)period=period.AddMonths(-1);Draw();});
        Label(month,period.ToString("MMMM yyyy",Tr),17,White);
        ButtonFor(month,"›",delegate{if(period.Year<9999)period=period.AddMonths(1);Draw();});
        ButtonFor(month,"Bu ay",delegate{period=DateTime.Today;Draw();});
        var data=plan.Ledger.Where(x=>x.Day.Year==period.Year && x.Day.Month==period.Month).ToList();
        var expenses=data.Where(x=>x.Paid && x.Kind=="Gider").ToList();
        decimal spent=expenses.Sum(x=>x.Amount),earned=data.Where(x=>x.Paid && x.Kind=="Gelir").Sum(x=>x.Amount);
        Label(summary,"Gelir   "+Money(earned)+"      Gider   "+Money(spent)+"      Fark   "+Money(earned-spent),19,Mint);
        foreach(var group in expenses.GroupBy(x=>x.Category).OrderByDescending(g=>g.Sum(x=>x.Amount))){
            var total=group.Sum(x=>x.Amount);Label(summary,group.Key+"   "+Money(total),14,White);Progress(summary,total,spent);
        }
        var pending=plan.Ledger.Where(x=>!x.Paid).OrderBy(x=>x.Day).ToList();
        var due=Card(page,"Bekleyen işlemler   ·   "+pending.Count);
        foreach(var x in pending) MovementRow(due,x);
        var accounts=Card(page,"Hesaplar ve borçlar");
        if(!plan.Accounts.Any())Label(accounts,"İlk bakiyeni eklemek için + Hesap / kart seç. Tutarlar Türk lirası cinsinden.",15,White);
        foreach(var a in plan.Accounts){
            var line=Row(accounts);
            Label(line,a+"   ·   "+a.Kind+(a.Network=="Yok"?"":" · "+a.Network),16,White);
            var net=Balance(a);Label(line,Money(net),18,net<0?ColorOf("FFA891"):Mint);
            ButtonFor(line,"Düzenle",delegate{AccountDialog(a);});
            ButtonFor(line,"Sil",delegate{
                if(plan.Ledger.Any(x=>x.From==a.Id || x.To==a.Id)){MessageBox.Show("Önce bu hesaba bağlı işlemleri taşı veya sil.");return;}
                Delete(a.Name,delegate{plan.Accounts.Remove(a);});
            });
            if(a.Cut>0 || a.Due>0)Label(accounts,(a.Cut>0?"Ekstre günü "+a.Cut:"")+(a.Due>0?"    Son ödeme günü "+a.Due:""),14,Mint);
            if(a.Limit>0){
                Label(accounts,(a.Debt?"Limit ":"Hedef ")+Money(a.Limit),14,White);
                Progress(accounts,a.Debt?-net:net,a.Limit);
            }
        }
        var history=Card(page,"İşlem geçmişi   ·   "+period.ToString("MMMM",Tr));
        foreach(var x in data.Where(x=>x.Paid).OrderByDescending(x=>x.Day))MovementRow(history,x);
    }
    void MovementRow(Panel parent,Movement x){
        var row=Row(parent);
        string accounts=string.Join(" → ",new[]{x.From,x.To}.Where(id=>id!=null).Select(id=>plan.Accounts.First(a=>a.Id==id).ToString()));
        Label(row,Stamp(x.Day)+"   "+x.Name+" · "+x.Kind+"   "+Money(x.Amount),16,!x.Paid && x.Day<DateTime.Today?ColorOf("FFAD93"):White);
        ButtonFor(row,x.Paid?"Geri al":x.Bill?"Ödendi":"Gerçekleşti",delegate{x.Paid=!x.Paid;UpdateView();},!x.Paid);
        ButtonFor(row,"Düzenle",delegate{MovementDialog(x.Kind,x);});
        ButtonFor(row,"Sil",delegate{Delete(x.Name,delegate{plan.Ledger.Remove(x);});});
        Label(parent,accounts+"   ·   "+x.Category,13,Mint);
    }

    Journey current;
    bool exploring,starsOnly;
    string filter="",query="";
    string[] destination;
    List<string[]> cities;
    BitmapSource atlas;
    void LoadCities(){
        if(cities!=null)return;
        using(var reader=new StreamReader(typeof(Planner).Assembly.GetManifestResourceStream("Cities")))
            cities=reader.ReadToEnd().Trim().Split('\n').Select(s=>s.Trim().Split('|')).ToList();
        using(var stream=typeof(Planner).Assembly.GetManifestResourceStream("Atlas"))
            atlas=BitmapDecoder.Create(stream,BitmapCreateOptions.None,BitmapCacheOption.OnLoad).Frames[0];
        destination=cities[0];
    }
    string[] FindCity(string city){
        return cities.FirstOrDefault(c=>c[3].Split(',').Concat(new[]{c[0]}).Any(n=>n.Length>0 &&
            CultureInfo.InvariantCulture.CompareInfo.Compare(n,city.Trim(),CompareOptions.IgnoreCase|CompareOptions.IgnoreNonSpace)==0));
    }
    void Banner(Panel parent,string city,string subtitle){
        int index=cities.IndexOf(FindCity(city));
        if(index<0 || index>5)index=8;
        int w=atlas.PixelWidth/3,h=atlas.PixelHeight/3;
        var crop=new CroppedBitmap(atlas,new Int32Rect(w*(index%3)+3,h*(index/3)+3,w-6,h-6));
        var body=new StackPanel{Background=new LinearGradientBrush(Color.FromArgb(233,6,22,46),Color.FromArgb(65,9,56,112),0.0)};
        var text=new StackPanel{Margin=new Thickness(20)};
        body.Children.Add(text);Label(text,city,36,White).FontWeight=FontWeights.Bold;Label(text,subtitle,17,White);
        parent.Children.Add(new Border{Background=new ImageBrush(crop){Stretch=Stretch.UniformToFill},Child=body,Margin=new Thickness(0,12,0,8)});
    }
    void JourneyDialog(Journey old,string[] city){
        var j=old??new Journey();
        Edit("Seyahat planla",p=>{
            var title=Input(p,"Şehir",city==null?j.City:city[0]);
            var country=Input(p,"Ülke",city==null?j.Country:city[1]);
            var first=CalendarField(p,"Gidiş",j.Start);
            var last=CalendarField(p,"Dönüş",j.End);
            var people=Input(p,"Kişi sayısı",j.People);
            var budget=Input(p,"Bütçe",j.Budget);
            var currency=Input(p,"Para birimi",city==null?j.Currency:city[2]);currency.MaxLength=3;
            currency.IsEnabled=!j.Stops.Any(s=>s.Price>0);
            var notes=Input(p,"Yol arkadaşları, bağlantılar ve notlar",j.Notes,true);
            var packing=Input(p,"Hazırlık listesi · her satıra bir madde",j.Checklist,true);
            return delegate{
                var name=Required(title);var start=DateOf(first);var end=DateOf(last);
                Require(end>=start && (end-start).Days<=365,"Gidiş ve dönüş arası 1–366 gün olmalı.");
                var shift=start-j.Start;
                Require(j.Stops.All(s=>s.Day.Date-j.Start<=end-start && (s.Kind!="Otel" || s.Departure.Date-j.Start<=end-start)),"Dışarıda kalan durakları önce taşı.");
                int count=Number(people,1,99);var total=Amount(budget);string code=Required(currency).ToUpperInvariant();
                Require(code.Length==3 && code.All(c=>c>='A' && c<='Z'),"Üç harfli para birimi gir.");
                foreach(var s in j.Stops){s.Day+=shift;if(s.Kind=="Otel")s.Departure+=shift;}
                j.Start=start;j.End=end;j.City=name;j.Country=country.Text.Trim();j.Budget=total;
                j.People=count;j.Currency=code;j.Notes=notes.Text;j.Checklist=packing.Text;
                if(old==null)plan.Trips.Add(j);
                current=j;filter="";exploring=false;
            };
        });
    }
    void StopDialog(Journey j,Stop old,string kind,string name){
        var x=old??new Stop{Day=j.Start.AddHours(10),Departure=j.End,Kind=kind,Name=name};
        Edit("Rota ayrıntıları",p=>{
            var type=Choice(p,"Tür",new[]{"Uçuş","Tren","Otobüs","Feribot","Bilet","Otel","Gezi"},x.Kind);
            var title=Input(p,"Ad",x.Name);
            var location=Input(p,"Adres veya güzergâh",x.Address);
            var day=CalendarField(p,"Tarih",x.Day.Date);
            var time=Input(p,"Yerel saat",x.Day.ToString("HH:mm",Tr));
            var hotel=new StackPanel();p.Children.Add(hotel);
            var end=CalendarField(hotel,"Otelden çıkış",x.Departure);
            var needs=Check(p,"Giriş bileti gerekiyor",x.NeedsTicket);
            var booking=new StackPanel();p.Children.Add(booking);
            var booked=Check(booking,"Bilet alındı / rezervasyon onaylandı",x.Booked);
            var code=Input(booking,"PNR veya rezervasyon kodu",x.Code);
            Action refresh=delegate{
                var k=(string)type.SelectedItem;
                hotel.Visibility=k=="Otel"?Visibility.Visible:Visibility.Collapsed;
                needs.Visibility=k=="Gezi"?Visibility.Visible:Visibility.Collapsed;
                booking.Visibility=k!="Gezi" || needs.IsChecked==true?Visibility.Visible:Visibility.Collapsed;
            };
            type.SelectionChanged+=delegate{refresh();};needs.Click+=delegate{refresh();};refresh();
            var price=Input(p,"Tutar · "+j.Currency,x.Price);
            var paid=Check(p,"Ödendi",x.Paid);
            var notes=Input(p,"Notlar",x.Notes,true);
            return delegate{
                var text=Required(title);var d=DateOf(day);var checkout=type.Text=="Otel"?DateOf(end):d;
                Require(d>=j.Start && checkout>=d && checkout<=j.End,"Tarihleri seyahat aralığında seç.");
                DateTime clockValue;
                Require(DateTime.TryParseExact(time.Text,new[]{"H:mm","HH:mm"},Tr,DateTimeStyles.None,out clockValue),"Saati 09:30 biçiminde yaz.");
                var amount=Amount(price);
                x.Name=text;x.Kind=type.Text;x.Day=d+clockValue.TimeOfDay;x.Departure=checkout;x.Booked=booked.IsChecked==true;
                x.Code=code.Text;x.Price=amount;x.Paid=paid.IsChecked==true;x.NeedsTicket=needs.IsChecked==true;
                x.Address=location.Text;x.Notes=notes.Text;
                if(old==null)j.Stops.Add(x);filter="";
            };
        });
    }
    void Explore(){
        var top=Row(page);
        ButtonFor(top,"‹ Seyahate dön",delegate{exploring=false;Draw();});
        Label(top,"Yeni rota keşfet",24,White);
        Banner(page,destination[0],destination[1]+"   ·   "+destination[2]);
        var sights=Card(page,"Görülmesi gerekenler");
        Label(sights,string.Join("   •   ",destination.Skip(4)),17,White);
        var actions=Row(sights);
        ButtonFor(actions,"Bu rotayı planla",delegate{JourneyDialog(null,destination);},true);
        ButtonFor(actions,plan.Stars.Contains(destination[0])?"♥ Favoriden çıkar":"♡ Favoriye ekle",delegate{
            if(!plan.Stars.Remove(destination[0]))plan.Stars.Add(destination[0]);UpdateView();
        });
        var list=Card(page,"52 rota   ·   Şehir veya ülke ara");
        var bar=Row(list);var search=Field(bar,260);search.Text=query;
        ButtonFor(bar,starsOnly?"Tüm şehirler":"♥ Favoriler",delegate{starsOnly=!starsOnly;Draw();});
        var results=Row(list);
        Action resultsForQuery=delegate{
            results.Children.Clear();
            foreach(var c in cities.Where(a=>(!starsOnly || plan.Stars.Contains(a[0])) &&
                CultureInfo.InvariantCulture.CompareInfo.IndexOf(a[0]+" "+a[1]+" "+a[3],query,CompareOptions.IgnoreCase|CompareOptions.IgnoreNonSpace)>=0)){
                ButtonFor(results,c[0]+" · "+c[1],delegate{destination=c;Draw();((ScrollViewer)Content).ScrollToTop();},destination==c);
            }
            if(results.Children.Count==0)Label(results,"Eşleşen rota yok. Seyahat ekranından kendi şehrini ekleyebilirsin.",15,White);
        };
        search.TextChanged+=delegate{query=search.Text.Trim();resultsForQuery();};resultsForQuery();
    }
    void StopRow(Panel parent,Journey j,Stop s,bool visit){
        var line=Row(parent);
        Label(line,s.Day.ToString("d MMM HH:mm",Tr)+(s.Kind=="Otel"?" → "+Stamp(s.Departure):"")+"   "+s.Name,16,White);
        if(visit)ButtonFor(line,s.Done?"✓ Gezildi":"Gezilecek",delegate{s.Done=!s.Done;UpdateView();},s.Done);
        else ButtonFor(line,s.Kind=="Otel"?(s.Booked?"✓ Onaylandı":"Onay bekliyor"):(s.Booked?"✓ Alındı":"Alınacak"),
            delegate{s.Booked=!s.Booked;UpdateView();},s.Booked);
        ButtonFor(line,"Düzenle",delegate{StopDialog(j,s,null,null);});
        ButtonFor(line,"Sil",delegate{Delete(s.Name,delegate{j.Stops.Remove(s);});});
        Label(parent,s.Kind+"   ·   "+s.Price.ToString("N2",Tr)+" "+j.Currency+(s.Paid?"   ·   Ödendi":"")+
            (s.Address==""?"":"   ·   "+s.Address),14,Accent);
    }
    void Travel(){
        LoadCities();
        if(exploring){Explore();return;}
        var header=Row(page);Label(header,"Seyahat",28,White);
        ButtonFor(header,"+ Seyahat planla",delegate{JourneyDialog(null,null);},true);
        var trips=plan.Trips.OrderBy(x=>x.Start).ToList();
        if(current==null)current=trips.FirstOrDefault(x=>x.End>=DateTime.Today)??trips.LastOrDefault();
        var choices=Row(page);
        foreach(var trip in trips)ButtonFor(choices,trip.City+" · "+Stamp(trip.Start),delegate{current=trip;filter="";Draw();},trip==current);
        var j=current;
        if(j==null)Banner(page,"İlk seyahatini planla","Biletlerini, otelini ve günlük rotanı burada takip et.");
        else{
            Banner(page,j.City,j.Country+"   ·   "+Stamp(j.Start)+" – "+Stamp(j.End)+"   ·   "+j.People+" kişi");
            var options=Row(page);
            ButtonFor(options,"Düzenle",delegate{JourneyDialog(j,null);});
            ButtonFor(options,"Seyahati sil",delegate{Delete(j.City,delegate{plan.Trips.Remove(j);current=null;filter="";});});
            var sorted=j.Stops.OrderBy(s=>s.Day).ToList();
            var tickets=sorted.Where(s=>s.Ticket).ToList();
            var section=Card(page,"Biletler");
            var tools=Row(section);
            ButtonFor(tools,"+ Bilet",delegate{StopDialog(j,null,"Uçuş","");},true);
            foreach(string key in new[]{"","Alınacak","Alınan"}){
                int count=tickets.Count(s=>key=="" || s.Booked==(key=="Alınan"));
                ButtonFor(tools,(key==""?"Tümü":key)+" ("+count+")",delegate{filter=key;Draw();},filter==key);
            }
            foreach(var s in tickets.Where(s=>filter=="" || s.Booked==(filter=="Alınan")))StopRow(section,j,s,false);
            var hotel=Card(page,"Konaklama");
            ButtonFor(hotel,"+ Otel",delegate{StopDialog(j,null,"Otel","");});
            foreach(var s in sorted.Where(s=>s.Kind=="Otel"))StopRow(hotel,j,s,false);
            var places=Card(page,"Gezilecek yerler");
            var add=Row(places);ButtonFor(add,"+ Yer",delegate{StopDialog(j,null,"Gezi","");},true);
            var guide=FindCity(j.City);
            if(guide!=null)foreach(string sight in guide.Skip(4).Where(n=>!sorted.Any(s=>s.Name==n)))
                ButtonFor(add,"+ "+sight,delegate{StopDialog(j,null,"Gezi",sight);});
            foreach(var s in sorted.Where(s=>s.Kind=="Gezi"))StopRow(places,j,s,true);
            var route=Card(page,"Günlük rota");
            foreach(var group in sorted.GroupBy(s=>s.Day.Date)){
                Label(route,Stamp(group.Key),17,Accent);
                foreach(var s in group)Label(route,s.Day.ToString("HH:mm",Tr)+"   "+s.Name+"   "+s.Notes,15,White);
            }
            var budget=Card(page,"Seyahat bütçesi   ·   "+j.Currency);
            var total=sorted.Sum(s=>s.Price);
            Label(budget,"Toplam "+total.ToString("N2",Tr)+"    Ödenen "+sorted.Where(s=>s.Paid).Sum(s=>s.Price).ToString("N2",Tr)+
                 "    Kalan bütçe "+(j.Budget-total).ToString("N2",Tr),17,White);
            Progress(budget,total,j.Budget);
            var notes=Card(page,"Hazırlık ve notlar");
            var items=j.Checklist.Replace("\r","").Split('\n');
            for(int i=0;i<items.Length;i++){
                int pos=i;var item=items[i].Trim();if(item=="")continue;
                bool done=item.StartsWith("✓ ");
                var check=Check(notes,done?item.Substring(2):item,done);
                check.Click+=delegate{items[pos]=(check.IsChecked==true?"✓ ":"")+check.Content;j.Checklist=string.Join("\n",items);Save();};
            }
            Label(notes,j.Notes,15,White);
            ButtonFor(notes,"Listeyi düzenle",delegate{JourneyDialog(j,null);});
        }
        var explore=Card(page,"Yeni rota keşfet");
        ButtonFor(explore,"52 çevrimdışı rota ve favoriler   ↗",delegate{exploring=true;Draw();((ScrollViewer)Content).ScrollToTop();},true);
    }
    void TestModules(){
        var cash=new Account{Name="Hesap",Bank=Banks[0],Kind="Vadesiz",Opening=1000};
        var card=new Account{Name="Kart",Bank=Banks[1],Kind="Kredi kartı",Opening=300,Due=20,Cut=10};
        plan.Accounts.Add(cash);plan.Accounts.Add(card);
        var bill=new Movement{Kind="Ekstre",From=cash.Id,To=card.Id,Amount=124.50m};
        plan.Ledger.Add(bill);
        Require(Balance(cash)==1000,"Bekleyen ödeme");
        bill.Paid=true;
        Require(Balance(cash)==875.50m && Balance(card)==-175.50m,"Ödeme");
        var j=new Journey{City="Prag",Country="Çekya",Currency="CZK"};
        j.Stops.Add(new Stop{Kind="Uçuş",Booked=true,Day=j.Start});
        j.Stops.Add(new Stop{Kind="Gezi",NeedsTicket=true,Day=j.Start});
        j.Stops.Add(new Stop{Kind="Otel",Day=j.Start,Departure=j.End});
        plan.Trips.Add(j);
        tab=4;exploring=true;Draw();UpdateLayout();exploring=false;
        Require(Accent==TravelSky && Background==TravelNavy,"Seyahat teması");
        Require(cities.Count==52 && FindCity("Barcelona")[0]=="Barselona" && j.Stops.Count(s=>s.Ticket)==2,"Rehber");
    }
}
