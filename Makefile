.PHONY: run build clean
PORT = 8080
run:
	swipl -s server.pl -g "server($(PORT))"

kill-swipl:
	@pkill -f "swipl" || true
