using System;
using System.Collections.Generic;
using System.IO;

namespace PathPredictor
{
    /// <summary>
    /// Pure, dependency-free completion logic: given a bare word prefix and a
    /// directory, return the full completed sub-directory names (with trailing
    /// separator). PSReadLine expects suggestions to start with the user input.
    /// Kept free of PowerShell types so it can be unit-tested directly.
    /// </summary>
    public static class PathCompletion
    {
        private const int MaxSuggestions = 10;

        public static IReadOnlyList<string> GetCompletions(string? prefix, string? currentDirectory)
        {
            var result = new List<string>();
            try
            {
                if (string.IsNullOrEmpty(prefix) || string.IsNullOrEmpty(currentDirectory))
                {
                    return result;
                }

                if (!IsPlainName(prefix) || !Directory.Exists(currentDirectory))
                {
                    return result;
                }

                foreach (string dir in Directory.EnumerateDirectories(currentDirectory))
                {
                    string name = Path.GetFileName(dir);
                    if (name.Length == 0 || !name.StartsWith(prefix, StringComparison.OrdinalIgnoreCase))
                    {
                        continue;
                    }

                    // Keep the user's typed prefix so the suggestion always starts
                    // with the input, whatever comparison PSReadLine uses.
                    string completed = prefix + name.Substring(prefix.Length) + Path.DirectorySeparatorChar;
                    result.Add(completed);

                    if (result.Count >= MaxSuggestions)
                    {
                        break;
                    }
                }

                result.Sort(StringComparer.OrdinalIgnoreCase);
            }
            catch
            {
                // A prediction must never throw: PSReadLine treats it as a failed source.
                result.Clear();
            }

            return result;
        }

        private static bool IsPlainName(string prefix)
        {
            if (prefix.Length > 260)
            {
                return false;
            }

            // Only bare names: no path separators, quotes, redirections or whitespace.
            foreach (char c in prefix)
            {
                if (char.IsWhiteSpace(c) || c is '\\' or '/' or ':' or '*' or '?' or '"' or '<' or '>' or '|' or '\'' or '`')
                {
                    return false;
                }
            }

            // Not a parameter, variable, drive, relative marker or home shortcut.
            return prefix[0] is not ('-' or '$' or '.' or '~' or '@');
        }
    }
}
