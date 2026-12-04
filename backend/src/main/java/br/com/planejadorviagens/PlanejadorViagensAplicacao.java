package br.com.planejadorviagens;

import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.boot.context.properties.ConfigurationPropertiesScan;

@SpringBootApplication
@ConfigurationPropertiesScan
public class PlanejadorViagensAplicacao {

    public static void main(String[] args) {
        SpringApplication.run(PlanejadorViagensAplicacao.class, args);
    }
}
