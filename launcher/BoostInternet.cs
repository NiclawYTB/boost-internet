using System;
using System.Diagnostics;
using System.IO;
using System.Reflection;
using System.Security.Cryptography;
using System.Windows.Forms;

[assembly: AssemblyTitle("Boost Internet")]
[assembly: AssemblyVersion("1.3.0.0")]

// Lanceur : extrait les scripts embarques dans un dossier temporaire puis ouvre directement
// le tableau de bord (Dashboard-Boost.ps1), qui integre toutes les fonctions
// (surveillance, test de debit, boost, annulation, diagnostic, suivi, rapports).
static class Program
{
    [STAThread]
    static int Main()
    {
        string dir;
        try { dir = Extract(); }
        catch (Exception ex)
        {
            MessageBox.Show("Impossible de preparer les scripts : " + ex.Message, "Boost Internet", MessageBoxButtons.OK, MessageBoxIcon.Error);
            return 1;
        }

        ProcessStartInfo psi = new ProcessStartInfo();
        psi.FileName = "powershell.exe";
        psi.Arguments = "-NoLogo -NoProfile -STA -ExecutionPolicy Bypass -WindowStyle Hidden -File \"" + Path.Combine(dir, "Dashboard-Boost.ps1") + "\"";
        psi.WorkingDirectory = dir;
        psi.UseShellExecute = false;
        psi.CreateNoWindow = true;
        psi.RedirectStandardError = true;

        try
        {
            using (Process p = Process.Start(psi))
            {
                string err = p.StandardError.ReadToEnd();
                p.WaitForExit();
                if (p.ExitCode != 0)
                {
                    if (err.Length > 600) err = err.Substring(0, 600) + "...";
                    MessageBox.Show("Le tableau de bord n'a pas pu demarrer (Windows PowerShell 5.1 requis).\n\n" + err, "Boost Internet", MessageBoxButtons.OK, MessageBoxIcon.Error);
                    return p.ExitCode;
                }
            }
        }
        catch (Exception ex)
        {
            MessageBox.Show("Impossible de lancer PowerShell : " + ex.Message, "Boost Internet", MessageBoxButtons.OK, MessageBoxIcon.Error);
            return 1;
        }
        return 0;
    }

    // Extrait les scripts dans un dossier temporaire propre a cette version de l'exe.
    static string Extract()
    {
        Assembly asm = Assembly.GetExecutingAssembly();
        string hash;
        using (SHA1 sha = SHA1.Create())
        using (FileStream fs = File.OpenRead(asm.Location))
            hash = BitConverter.ToString(sha.ComputeHash(fs)).Replace("-", "").Substring(0, 10);
        string dir = Path.Combine(Path.GetTempPath(), "BoostInternet-" + hash);
        Directory.CreateDirectory(dir);
        foreach (string name in asm.GetManifestResourceNames())
        {
            using (Stream s = asm.GetManifestResourceStream(name))
            using (FileStream o = File.Create(Path.Combine(dir, name)))
                s.CopyTo(o);
        }
        return dir;
    }
}
