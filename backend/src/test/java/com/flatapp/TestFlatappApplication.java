package com.flatapp;

import org.springframework.boot.SpringApplication;

public class TestFlatappApplication {

	public static void main(String[] args) {
		SpringApplication.from(FlatappApplication::main).with(TestcontainersConfiguration.class).run(args);
	}

}
