@{
    ExcludeRules = @(
        # Command nouns follow the WSLC domain vocabulary rather than singular nouns.
        'PSUseSingularNouns'
        # State-changing commands expose their own confirmation parameters instead of ShouldProcess.
        'PSUseShouldProcessForStateChangingFunctions'
        # Empty catch blocks are intentional for best-effort cleanup and completion.
        'PSAvoidUsingEmptyCatchBlock'
    )
}
