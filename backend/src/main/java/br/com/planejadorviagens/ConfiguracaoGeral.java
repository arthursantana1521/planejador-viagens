package br.com.planejadorviagens;

import java.time.Clock;

import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

@Configuration
public class ConfiguracaoGeral {

    /** Relógio injetável: nos testes dá para usar um horário fixo. */
    @Bean
    Clock relogio() {
        return Clock.systemUTC();
    }
}
