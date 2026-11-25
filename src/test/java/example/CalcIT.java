package example;

import static org.junit.jupiter.api.Assertions.assertTrue;

import org.junit.jupiter.api.Test;

class CalcIT {
    /** Fails unless run with -DargLine=-Dit.pass=true. */
    @Test
    void integrationTest() {
        assertTrue(Boolean.getBoolean("it.pass"), "integration test fails");
    }
}
