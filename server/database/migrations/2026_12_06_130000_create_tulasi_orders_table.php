<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/** Satu baris per transaksi Tulasi: kunci idempotensi supaya satu order tidak memotong dua kali. */
return new class extends Migration
{
    public function up(): void
    {
        Schema::create('tulasi_orders', function (Blueprint $table) {
            $table->id();
            $table->string('order_no', 64)->unique();
            $table->unsignedBigInteger('user_id')->index();
            $table->bigInteger('amount');
            $table->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('tulasi_orders');
    }
};
