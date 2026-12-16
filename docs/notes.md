> Notes below predate the move to Claude Code Projects. The scripted pipeline they refer to is preserved at tag `last-orchestrated-state`.

# Learning
## excessive testing
The developer agent write tests to validate the behavior of some base Java (like, java.time) and 3rd party packages and had to be corrected. I had to tell it to check that tests were all testing our code. And explicitly to update its handoff to reflect the test removals. It's POSSIBLE the codereview agent would have caught it, and if i see this behavior again i'll check to see. but if one agent was able to make this mistake a review agent is equally likely. maybe a note in its definition to verify tests only cover our own code would help there.

I am not certain if that was the developer agent doing it, of a 'base' claude agent. i typed the prompts into the same claude panel used to invoke the pipeline slash commands.
`Why are the tests verifying the behavior of a base Java package?` - java.time test in open in focus file removed
`Review other tests to ensure we are only testing the behavior of our own code.` additional tests removed
`update your handoff to note the deleted tests and why.` handoff updated.

*Developer and QA agents updated with explicit instructions to test only project code.*

## permissions
developer needs DELETE, or else it can't clean up code files that should be removed and leaves stubs behind.

## code review
include verbiage about identifying findings to improve reference stability. "consistently label findings as C## for critical, W## for warnings, or O## for observations which may not need remediation."

Include explicit instruction to ignore deferred findings. 
/pipeline:codereview 03  "ui layer" Where findings from previous sessions were deferred consider the rationale and it it is sound do not re-raise the same finding.

*Code review agent updated to fomralize the above and to treat it's handoff as a running log for multiple review passes.*

Not sure how to handle deferrence where the fix agent was wrong. perhaps manual update to the initial review saying don't defer, then rerun fix?

# Agent notes
i have 6 agents
architect, codereview, designer, developer, devops, and qa

multiple slash commands can invoke the same agent. i tend to use the agent name and the command name interchangably.

the developer agent seems to work best with a clean session, the codereview agent seems to work best reusing the same session
