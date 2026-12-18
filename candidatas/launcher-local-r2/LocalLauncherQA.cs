using System;
using System.IO;
using System.Linq;
using System.Windows.Forms;
namespace MiniMundos.Launcher {
  static class LocalLauncherQA {
    [STAThread] static int Main() {
      try {
        var items=FirstLifeCandidate.LocalCatalog();
        if(items.Length!=4 || items.Any(x=>!x.IsLocal)) throw new Exception("catalogo local");
        string root=Path.Combine(Path.GetTempPath(),"MM-Launcher-LocalQA-"+Guid.NewGuid().ToString("N").Substring(0,8));
        Directory.CreateDirectory(root);
        var store=new Store(root);
        var r2=FirstLifeCandidate.OrderedGroup(items,false).First();
        if(r2.Id!="local-cumulativa-r2" || FirstLifeCandidate.OrderedGroup(items,true).Count()!=3) throw new Exception("ordenacao");
        foreach(var x in items) {
          var archive=x.GetArchive(store);
          var entry=x.PrepareRun(store,archive);
          if(!File.Exists(entry)) throw new Exception("entrada ausente");
          Console.WriteLine("PREPARE_PASS "+x.Id);
        }
        bool blocked=false;
        using(var stream=new MemoryStream())
        using(var writer=new StreamWriter(stream)) {
          var text="{\"schema\":1,\"candidates\":[{\"id\":\"local-falso\",\"title\":\"X\",\"zip_url\":\"https://github.com/adilsonsenabio-lang/Minimundos/releases/download/v1/a.zip\",\"launcher\":\"JOGAR-X.cmd\",\"sha256\":\""+new string('a',64)+"\"}]}";
          try { FirstLifeCandidate.Parse(text); } catch(LauncherError) {blocked=true;}
        }
        if(!blocked) throw new Exception("catalogo remoto nao pode injetar entrada local");
        using(var form=new FirstLifeCandidatesWindow(store)) form.CheckInterface();
        string code=r2.Play(store,true).ToString(); Console.WriteLine("R2_GAME_EXIT="+code);
        return code=="0"?0:3;
      }catch(Exception e){Console.Error.WriteLine(e);return 2;}
    }
  }
}
