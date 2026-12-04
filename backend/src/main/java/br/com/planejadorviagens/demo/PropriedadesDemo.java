package br.com.planejadorviagens.demo;

import org.springframework.boot.context.properties.ConfigurationProperties;

/** Seção "demo" do application.yml. Senha vazia = login de demonstração desligado. */
@ConfigurationProperties("demo")
public record PropriedadesDemo(String senha, String dominioEmail) {
}
