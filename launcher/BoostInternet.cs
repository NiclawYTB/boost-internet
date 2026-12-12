using System;
using System.Diagnostics;
using System.IO;
using System.Reflection;
using System.Security.Cryptography;
using System.Windows.Forms;

[assembly: AssemblyTitle("Boost Internet")]
[assembly: AssemblyVersion("1.3.0.0")]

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
                    MessageBox.Show("Le tableau de bord n'a pas pu demarrer (Windows PowerShell 5.1 requis).\\n\\n" + err, "Boost Internet", MessageBoxButtons.OK, MessageBoxIcon.Error);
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

    // Le dossier est versionne par le hash de l'EXE. Les ressources deja extraites
    // et identiques sont conservees : aucun ecrasement disque a chaque lancement.
    static string Extract()
    {
        Assembly asm = Assembly.GetExecutingAssembly();
        string hash;
        using (SHA256 sha = SHA256.Create())
        using (FileStream fs = File.OpenRead(asm.Location))
            hash = BitConverter.ToString(sha.ComputeHash(fs)).Replace("-", "").Substring(0, 16);

        string dir = Path.Combine(Path.GetTempPath(), "BoostInternet-" + hash);
        Directory.CreateDirectory(dir);

        string[] names = asm.GetManifestResourceNames();
        bool hasDashboard = false;
        foreach (string name in names)
        {
            if (String.IsNullOrEmpty(name) || Path.GetFileName(name) != name)
                throw new InvalidDataException("Nom de ressource embarquee invalide.");

            if (String.Equals(name, "Dashboard-Boost.ps1", StringComparison.OrdinalIgnoreCase))
                hasDashboard = true;

            using (Stream resource = asm.GetManifestResourceStream(name))
            {
                if (resource == null) throw new InvalidDataException("Ressource embarquee introuvable : " + name);
                using (MemoryStream buffer = new MemoryStream())
                {
                    resource.CopyTo(buffer);
                    byte[] content = buffer.ToArray();
                    string destination = Path.Combine(dir, name);
                    bool unchanged = false;

                    if (File.Exists(destination) && new FileInfo(destination).Length == content.Length)
                    {
                        using (SHA256 sha = SHA256.Create())
                        using (FileStream existing = File.OpenRead(destination))
                        {
                            string existingHash = BitConverter.ToString(sha.ComputeHash(existing));
                            string resourceHash = BitConverter.ToString(sha.ComputeHash(content));
                            unchanged = String.Equals(existingHash, resourceHash, StringComparison.Ordinal);
                        }
                    }

                    if (!unchanged)
                    {
                        string temporary = destination + "." + Guid.NewGuid().ToString("N") + ".tmp";
                        try
                        {
                            File.WriteAllBytes(temporary, content);
                            if (File.Exists(destination)) File.Replace(temporary, destination, null);
                            else File.Move(temporary, destination);
                        }
                        finally
                        {
                            if (File.Exists(temporary)) File.Delete(temporary);
                        }
                    }
                }
            }
        }

        if (!hasDashboard) throw new InvalidDataException("Dashboard-Boost.ps1 absent des ressources de l'EXE.");
        return dir;
    }
}
