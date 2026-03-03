## Valgrind run (auto quit)

To avoid force-killing `tutra` during leak analysis, you can auto-quit after N ticks:



## Valgrind run (auto quit)

To avoid force-killing `tutra` during leak analysis, you can auto-quit after N ticks:

```bash
TUTRA_AUTO_QUIT_TICKS=120 valgrind --leak-check=full --track-fds=all --log-file=valgrind.log ./.lake/build/bin/tutra
scripts/summarize_valgrind.sh valgrind.log valgrind.summary.txt