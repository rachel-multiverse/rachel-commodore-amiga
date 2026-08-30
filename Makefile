# Rachel Amiga Client Makefile
# Uses vasm until Asm198x can coalesce repeated named sections (#409)

VASM ?= vasmm68k_mot
VASM_FLAGS = -Fhunkexe -kick1hunks -nowarn=62

BUILD_DIR = build
SRC_DIR = src

TARGET = $(BUILD_DIR)/rachel

.PHONY: all test conformance clean

all: $(BUILD_DIR) $(TARGET)
	@echo "Built: $(TARGET)"
	@ls -la $(TARGET)

test:
	python3 -m unittest discover -s tests -p 'test_*.py'

conformance:
	python3 conformance/run.py

$(BUILD_DIR):
	mkdir -p $(BUILD_DIR)

$(TARGET): $(SRC_DIR)/main.asm $(SRC_DIR)/*.asm $(SRC_DIR)/net/*.asm
	cd $(SRC_DIR) && $(VASM) $(VASM_FLAGS) -o ../$(TARGET) main.asm

clean:
	rm -rf $(BUILD_DIR)
