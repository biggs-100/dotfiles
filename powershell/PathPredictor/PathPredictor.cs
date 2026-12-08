using System;
using System.Collections.Generic;
using System.Management.Automation;
using System.Management.Automation.Language;
using System.Management.Automation.Subsystem;
using System.Management.Automation.Subsystem.Prediction;
using System.Threading;

namespace PathPredictor
{
    /// <summary>
    /// PSReadLine predictor that suggests the remainder of a sub-directory name
    /// when the user types a bare prefix at the command position (like fish).
    /// </summary>
    public sealed class PathCommandPredictor : ICommandPredictor
    {
        public static readonly Guid PredictorId = new Guid("7f2f4c1e-9a55-4b0e-8f3a-2c1d6e9b7a10");

        public Guid Id => PredictorId;

        public string Name => "PathPredictor";

        public string Description => "Suggests sub-directory names for a bare path prefix.";

        public SuggestionPackage GetSuggestion(PredictionClient client, PredictionContext context, CancellationToken cancellationToken)
        {
            if (cancellationToken.IsCancellationRequested)
            {
                return default;
            }

            Token? token = context.TokenAtCursor;
            if (token is null || !token.TokenFlags.HasFlag(TokenFlags.CommandName))
            {
                return default;
            }

            IReadOnlyList<string> completions = PathCompletion.GetCompletions(
                token.Text,
                GetCurrentDirectory(client));
            if (completions.Count == 0)
            {
                return default;
            }

            var suggestions = new List<PredictiveSuggestion>(completions.Count);
            foreach (string completion in completions)
            {
                suggestions.Add(new PredictiveSuggestion(completion));
            }

            return new SuggestionPackage(suggestions);
        }

        /// <summary>
        /// The current PowerShell location. PSReadLine provides it on the client
        /// since PowerShell 7.4; older hosts fall back to PP_CWD or the process CWD.
        /// </summary>
        private static string GetCurrentDirectory(PredictionClient client)
        {
            try
            {
                PathInfo? location = client?.CurrentLocation;
                if (location is not null && !string.IsNullOrEmpty(location.Path))
                {
                    return location.Path;
                }
            }
            catch
            {
                // Property missing on PowerShell < 7.4: fall through.
            }

            string? fromPrompt = Environment.GetEnvironmentVariable("PP_CWD");
            return string.IsNullOrEmpty(fromPrompt) ? Environment.CurrentDirectory : fromPrompt;
        }

        public bool CanAcceptFeedback(PredictionClient client, PredictorFeedbackKind feedback) => false;
        public void OnSuggestionDisplayed(PredictionClient client, uint session, int countOrIndex) { }

        public void OnSuggestionAccepted(PredictionClient client, uint session, string acceptedSuggestion) { }

        public void OnCommandLineAccepted(PredictionClient client, IReadOnlyList<string> history) { }

        public void OnCommandLineExecuted(PredictionClient client, string commandLine, bool success) { }
    }

    /// <summary>
    /// Registers the predictor when the module is imported and unregisters it on removal.
    /// </summary>
    public sealed class Init : IModuleAssemblyInitializer, IModuleAssemblyCleanup
    {
        public void OnImport()
        {
            SubsystemManager.RegisterSubsystem(SubsystemKind.CommandPredictor, new PathCommandPredictor());
        }

        public void OnRemove(PSModuleInfo psModuleInfo)
        {
            SubsystemManager.UnregisterSubsystem(SubsystemKind.CommandPredictor, PathCommandPredictor.PredictorId);
        }
    }
}
