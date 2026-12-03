// RobloxGameMaker.exe: a small launcher that runs app/RobloxGameMaker.ps1 (the whole app) inside itself,
// using the PowerShell that comes with Windows. It has no other code of its own.
//
// Which copy of the script it runs:
//   1. the one inside the downloaded template (%LOCALAPPDATA%\Roblox Game Maker\template\app\RobloxGameMaker.ps1),
//      which git keeps up to date from the official GitHub page, if that template is there;
//   2. otherwise the copy built into this exe (the first run, before the template is downloaded).
//
// Built by app/build.ps1 with the C# compiler that comes with Windows (.NET Framework 4), so C# 5 only.
//   RobloxGameMaker.exe                         opens the window
//   RobloxGameMaker.exe --selftest <file>       runs the checks without a window and writes them to <file>
//   RobloxGameMaker.exe --uninstall             uninstalls (Settings > Apps runs this). The script reads it from the
//                                               command line itself, so this file needs no code for it.
using System;
using System.IO;
using System.Reflection;
using System.Text;
using System.Threading;
using System.Windows.Forms;
using System.Management.Automation;
using System.Management.Automation.Runspaces;

[assembly: AssemblyTitle("Roblox Game Maker")]
[assembly: AssemblyProduct("Roblox Game Maker")]
[assembly: AssemblyDescription("Checks your PC and starts a new Roblox game with Claude")]
[assembly: AssemblyVersion(BuildInfo.Version)]
[assembly: AssemblyFileVersion(BuildInfo.Version)]

static class Program
{
    const string ScriptName = "RobloxGameMaker.ps1";

    static string LoadScript()
    {
        // the same folder the script uses ($env:LOCALAPPDATA)
        string local = Environment.GetEnvironmentVariable("LOCALAPPDATA");
        if (String.IsNullOrEmpty(local)) { local = Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData); }
        string installed = Path.Combine(local, @"Roblox Game Maker\template\app\" + ScriptName);
        string marker = Path.Combine(local, @"Roblox Game Maker\template\SETUP.md");
        if (File.Exists(installed) && File.Exists(marker))
        {
            return File.ReadAllText(installed, Encoding.UTF8);
        }
        using (Stream s = Assembly.GetExecutingAssembly().GetManifestResourceStream(ScriptName))
        using (StreamReader r = new StreamReader(s, Encoding.UTF8))
        {
            return r.ReadToEnd();
        }
    }

    [STAThread]
    static int Main(string[] args)
    {
        bool selfTest = args.Length >= 2 && args[0] == "--selftest";
        try
        {
            string script = LoadScript();
            InitialSessionState iss = InitialSessionState.CreateDefault();
            using (Runspace rs = RunspaceFactory.CreateRunspace(iss))
            {
                // the window needs the main (STA) thread
                rs.ApartmentState = ApartmentState.STA;
                rs.ThreadOptions = PSThreadOptions.UseCurrentThread;
                rs.Open();
                rs.SessionStateProxy.SetVariable("RgtExePath", Application.ExecutablePath);
                using (PowerShell ps = PowerShell.Create())
                {
                    ps.Runspace = rs;
                    ps.AddScript(script);
                    if (selfTest) { ps.AddParameter("SelfTest"); }
                    StringBuilder output = new StringBuilder();
                    foreach (PSObject o in ps.Invoke())
                    {
                        if (o != null) { output.AppendLine(o.ToString()); }
                    }
                    foreach (ErrorRecord e in ps.Streams.Error)
                    {
                        output.AppendLine("ERROR: " + e.ToString());
                    }
                    if (selfTest)
                    {
                        File.WriteAllText(args[1], output.ToString(), new UTF8Encoding(false));
                    }
                    return ps.HadErrors ? 1 : 0;
                }
            }
        }
        catch (Exception ex)
        {
            if (selfTest)
            {
                File.WriteAllText(args[1], "FAILED: " + ex.ToString(), new UTF8Encoding(false));
            }
            else
            {
                MessageBox.Show("Roblox Game Maker couldn't start:\n\n" + ex.Message, "Roblox Game Maker",
                    MessageBoxButtons.OK, MessageBoxIcon.Error);
            }
            return 1;
        }
    }
}
