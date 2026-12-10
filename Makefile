.PHONY: all build clean

all: build

build:
	bash scripts/build.sh

clean:
	rm -rf dist package/x86_64 package/aarch64 reports
