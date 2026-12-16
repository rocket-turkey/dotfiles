// Built by install-docker-launcher.ps1 on x64 Windows.
using System;
using System.ComponentModel;
using System.Diagnostics;
using System.IO;

[assembly: System.Reflection.AssemblyProduct("NixOS WSL Docker launcher")]

internal static class DockerWsl
{
    // Preserve Windows quoting, including empty arguments, exactly as supplied.
    private static string ArgumentTail()
    {
        string line = Environment.CommandLine;
        bool quoted = false;
        for (int i = 0; i < line.Length; i++)
        {
            if (line[i] == '"') quoted = !quoted;
            if (!quoted && (line[i] == ' ' || line[i] == '\t'))
                return line.Substring(i);
        }
        return "";
    }

    private static int Main()
    {
        // Load the NixOS PATH. User arguments are positional parameters only.
        const string prefix =
            "--distribution NixOS --exec /bin/sh -lc \"exec docker \\\"$@\\\"\" docker";
        var start = new ProcessStartInfo(
            Path.Combine(Environment.SystemDirectory, "wsl.exe"),
            prefix + ArgumentTail()) { UseShellExecute = false };

        // The child shares our console and receives Ctrl+C directly.
        Console.CancelKeyPress += (sender, e) => { e.Cancel = true; };
        try
        {
            using (var wsl = Process.Start(start))
            {
                wsl.WaitForExit();
                return wsl.ExitCode;
            }
        }
        catch (Win32Exception ex)
        {
            Console.Error.WriteLine("docker: unable to start WSL: " + ex.Message);
            return 1;
        }
    }
}
