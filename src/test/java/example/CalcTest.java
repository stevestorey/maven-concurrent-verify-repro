package example;

import static org.junit.jupiter.api.Assertions.assertEquals;

import org.junit.jupiter.api.Test;

class CalcTest {
    @Test
    void unitTest() {
        assertEquals(1, Calc.covered("a"));
    }
}
